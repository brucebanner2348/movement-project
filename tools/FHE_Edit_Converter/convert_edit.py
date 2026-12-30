#!/usr/bin/env python3
"""
FHE EDIT -> teams.txt / presets.txt Converter
---------------------------------------------
Converts any PES 2021 / SP Football Life / UML / custom patch EDIT00000000 into
FreeHeartEngine's `teams.txt` and `presets.txt` offline (no internet needed).

Features:
- Auto-detects FL_key.bin (Football Life) vs keyless (Steam PES 2021)
- Scans every team's P1 vs P3 formation role tables
- Reports all P1 == P3 teams and clearly explains the FHE caveat
- Gives the user a choice:
    (1) caveat : Keep EDIT untouched; export only teams with P1 != P3 in presets.txt
    (2) guess  : Apply an educated-guess attacking P3 shape derived from each team's
                 P1 composition/formation, write updated EDIT (verified round-trip),
                 and export matching presets.txt + teams.txt.
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
import tempfile
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional, Tuple

_THIS_DIR = Path(__file__).resolve().parent
_SYNC_DIR = _THIS_DIR.parent / "FHE_Edit_Tactics_Sync"
for _p in (_THIS_DIR, _SYNC_DIR):
    if _p.exists() and str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

from edit_io import (
    OFF_P1_ROLES,
    OFF_P3_ROLES,
    decrypt_edit,
    guess_formation_label,
    pack_edit,
    read_preset_sliders,
    read_tactics_offsets,
    read_team_names,
    role_key_from_bytes,
    verify_roundtrip,
    write_preset_sliders,
)

# Role code reference (PES 2021 / FL27):
# 0=GK, 1=CB, 2=LB, 3=RB, 4=DMF, 5=CMF, 6=LMF, 7=RMF, 8=AMF, 9=LWF, 10=RWF, 11=SS, 12=CF
ROLE_NAME = {
    0: "GK", 1: "CB", 2: "LB", 3: "RB", 4: "DMF", 5: "CMF",
    6: "LMF", 7: "RMF", 8: "AMF", 9: "LWF", 10: "RWF", 11: "SS", 12: "CF",
}


def find_decrypter(explicit: Optional[Path] = None) -> Path:
    if explicit and explicit.exists():
        return explicit.resolve()
    candidates = [
        _THIS_DIR / "tools" / "decrypter21.exe",
        _THIS_DIR / "decrypter21.exe",
        _SYNC_DIR / "tools" / "decrypter21.exe",
    ]
    for c in candidates:
        if c.exists():
            return c.resolve()
    found_in_path = shutil.which("decrypter21.exe") or shutil.which("decrypter21")
    if found_in_path:
        return Path(found_in_path).resolve()
    raise FileNotFoundError(
        "decrypter21.exe not found. Place it in tools\\decrypter21.exe next to this script, "
        "add it to PATH, or pass --decrypter <path>."
    )


def infer_profile_id(sliders: Dict[str, int]) -> int:
    """Infer FHE ProfileID (1..6) purely from EDIT sliders."""
    dl = sliders["def_line"]
    cm = sliders["compactness"]
    sr = sliders["support_range"]
    atk_s = sliders["atk_style"]   # 0=Counter, 1=Possession
    def_s = sliders["def_style"]   # 0=Frontline Press, 1=All-Out Defence
    prs = sliders["pressing"]      # 0=Aggressive, 1=Conservative

    if atk_s == 1 and dl >= 7 and def_s == 0:
        return 1 if sr <= 5 else 2   # High-line possession / fluid press
    if dl <= 4 and def_s == 1:
        return 6                     # Deep block / compact low line
    if atk_s == 0 and prs == 0 and dl >= 6:
        return 4                     # Aggressive counter-press / vertical
    if atk_s == 0 and def_s == 1 and cm >= 7:
        return 5                     # Mid-block counter
    if atk_s == 1 and dl >= 6:
        return 2                     # Possession balanced-high
    return 3                         # Balanced default


def _clamp_i(v: int, lo: int, hi: int) -> int:
    return max(lo, min(hi, int(v)))


def is_flat_default_sliders(s: Dict[str, int]) -> bool:
    """True when an EDIT team still uses flat Konami default sliders (5/5/5)."""
    return (
        s["support_range"] in (5, 0)
        and s["def_line"] in (5, 0)
        and s["compactness"] in (5, 0)
    )


def infer_p1_sliders_from_roles(p1_roles: bytes, current: Dict[str, int]) -> Tuple[Dict[str, int], bool]:
    """Guess realistic P1 sliders from formation composition when EDIT sliders are flat/missing."""
    if not is_flat_default_sliders(current):
        return dict(current), False
    cbs = sum(1 for r in p1_roles if r == 1)
    fbs = sum(1 for r in p1_roles if r in (2, 3))
    dmfs = sum(1 for r in p1_roles if r == 4)
    cmfs = sum(1 for r in p1_roles if r == 5)
    wides = sum(1 for r in p1_roles if r in (6, 7, 9, 10))
    amfs = sum(1 for r in p1_roles if r == 8)
    fwds = sum(1 for r in p1_roles if r in (9, 10, 11, 12))

    # Shape-based tactical defaults
    if cbs >= 3 and fbs >= 2:  # Back-5 low/mid block wingback shape
        atk_style, def_style, pressing = 0, 1, 1
        sr, dl, cm = 6, 4, 7
    elif cbs >= 3:  # Aggressive 3-4-3 / 3-5-2
        atk_style, def_style, pressing = 1, 0, 0
        sr, dl, cm = 5, 7, 6
    elif dmfs >= 2 and fwds <= 2:  # Compact double-pivot 4-2-3-1 / 4-2-2-2
        atk_style, def_style, pressing = 0, 1, 0
        sr, dl, cm = 5, 5, 7
    elif fwds >= 3 and (cmfs + amfs) >= 2:  # 4-3-3 high-tempo shape
        atk_style, def_style, pressing = 1, 0, 0
        sr, dl, cm = 4, 7, 6
    elif amfs >= 1 and wides == 0:  # Narrow diamond
        atk_style, def_style, pressing = 1, 0, 0
        sr, dl, cm = 4, 6, 8
    else:  # Classic 4-4-2 / balanced
        atk_style, def_style, pressing = 0, 1, 1
        sr, dl, cm = 6, 5, 6

    atk_area = 0 if wides >= 2 else 1  # Wide if 2+ flank roles, else Center
    return {
        "atk_style": atk_style,
        "atk_area": atk_area,
        "def_style": def_style,
        "pressing": pressing,
        "support_range": sr,
        "def_line": dl,
        "compactness": cm,
    }, True


def suggest_p3_sliders(p1_sliders: Dict[str, int], p1_roles: bytes, p3_roles: bytes) -> Dict[str, int]:
    """Derive a distinct attacking P3 preset slider set from P1 tactics."""
    p1_atk = sum(1 for r in p1_roles if r in (8, 9, 10, 11, 12))
    p3_atk = sum(1 for r in p3_roles if r in (8, 9, 10, 11, 12))
    push = 2 if p3_atk > p1_atk else 1
    sr_shift = -1 if p1_sliders["atk_style"] == 1 else 1
    return {
        "atk_style": p1_sliders["atk_style"],
        "atk_area": p1_sliders["atk_area"],
        "def_style": 0,  # Frontline Pressure in attacking preset
        "pressing": 0,   # Aggressive press
        "support_range": _clamp_i(p1_sliders["support_range"] + sr_shift, 2, 9),
        "def_line": _clamp_i(p1_sliders["def_line"] + push, 4, 9),
        "compactness": _clamp_i(p1_sliders["compactness"] - 1 if push == 2 else p1_sliders["compactness"], 4, 9),
    }


def infer_team_phys_style(sliders: Dict[str, int], prof_id: int) -> str:
    """Map team sliders + FHE ProfileID -> exact PhysProfile team_profiles.json style."""
    if prof_id in (1, 2) or (sliders["atk_style"] == 1 and sliders["def_line"] >= 7):
        return "Possession_Control"
    if prof_id == 4 or (sliders["def_style"] == 0 and sliders["pressing"] == 0):
        return "HighPress_Counter"
    if prof_id == 6 or (sliders["def_style"] == 1 and sliders["def_line"] <= 4):
        return "LowBlock_Counter"
    if sliders["atk_style"] == 0 and sliders["support_range"] >= 7:
        return "Physical_Direct"
    return "Balanced"


def guess_phys_profile(
    role: str | int,
    height: Optional[int] = None,
    weight: Optional[int] = None,
    age: Optional[int] = None,
    stats: Optional[Dict[str, float]] = None,
) -> str:
    """
    Guess one of the 7 exact PhysProfile archetypes from player role/type + optional bio/stats:
      Enforcer_CB | Pressing_Engine | Low_Gravity_Dribbler | Explosive_Sprinter |
      Fragile_Creator | Ironman_Playmaker | Balanced_Default
    """
    if isinstance(role, int):
        pos = ROLE_NAME.get(role, "CMF")
    else:
        pos = str(role or "CMF").strip().upper()
    pos_alias = {
        "ST": "CF", "LW": "LWF", "RW": "RWF", "LM": "LMF", "RM": "RMF",
        "CM": "CMF", "DM": "DMF", "CDM": "DMF", "CAM": "AMF", "AM": "AMF",
        "WB": "LB", "LWB": "LB", "RWB": "RB", "DF": "CB", "MF": "CMF", "FW": "CF",
    }
    pos = pos_alias.get(pos, pos)
    st = stats or {}
    h = height if height is not None else st.get("height")
    w = weight if weight is not None else st.get("weight")
    a = age if age is not None else st.get("age")
    spd = st.get("speed") or st.get("pace")
    sta = st.get("stamina")
    phy = st.get("physical_contact") or st.get("contact") or st.get("power")
    drb = st.get("dribbling")
    bal = st.get("balance")
    pas = st.get("low_pass") or st.get("pass")
    inj = st.get("injury_resistance")  # PES scale 1..3 (1=fragile)

    # 1. Explicit fragility / veteran signals when stats available
    if inj is not None and inj <= 1 and pos in ("AMF", "LWF", "RWF", "LMF", "RMF", "SS", "CF"):
        return "Fragile_Creator"
    if a is not None and a >= 31 and pos in ("CMF", "DMF", "AMF") and (pas is None or pas >= 80):
        return "Ironman_Playmaker"

    # 2. Stat-driven physical archetype classification
    if spd is not None and spd >= 87 and pos in ("LWF", "RWF", "LMF", "RMF", "LB", "RB", "CF", "SS"):
        return "Explosive_Sprinter"
    if drb is not None and bal is not None and drb >= 84 and bal >= 82 and (h is None or h <= 179):
        return "Low_Gravity_Dribbler"
    if phy is not None and phy >= 84 and (h is None or h >= 186):
        return "Enforcer_CB"
    if sta is not None and sta >= 86 and pos in ("CMF", "DMF", "LB", "RB", "LMF", "RMF"):
        return "Pressing_Engine"

    # 3. Role + bio fallback when full stats aren't present
    if pos == "CB":
        return "Enforcer_CB" if (h is None or h >= 183 or (w is not None and w >= 78)) else "Balanced_Default"
    if pos == "CF":
        if h is not None and h >= 188:
            return "Enforcer_CB"
        if spd is not None and spd >= 85:
            return "Explosive_Sprinter"
        return "Balanced_Default"
    if pos in ("LWF", "RWF"):
        if h is not None and h <= 175:
            return "Low_Gravity_Dribbler"
        return "Explosive_Sprinter"
    if pos == "AMF":
        if a is not None and a >= 30:
            return "Ironman_Playmaker"
        return "Low_Gravity_Dribbler"
    if pos == "SS":
        return "Low_Gravity_Dribbler" if (h is None or h <= 178) else "Explosive_Sprinter"
    if pos in ("DMF", "CMF"):
        if a is not None and a >= 30:
            return "Ironman_Playmaker"
        return "Pressing_Engine"
    if pos in ("LB", "RB", "LMF", "RMF"):
        return "Pressing_Engine"
    return "Balanced_Default"


def build_player_type_table() -> Dict:
    """Reference role/sub-type -> PhysProfile archetype map (exact phys_profiles.json v1.1 keys)."""
    archetypes = {}
    for code, name in ROLE_NAME.items():
        archetypes[name] = guess_phys_profile(code)
    subtypes = {
        "Sweeper_GK": "Balanced_Default",
        "Tall_Stopper_CB": guess_phys_profile("CB", height=192, weight=88),
        "Ball_Playing_CB": "Balanced_Default",
        "Wingback_Engine": guess_phys_profile("LB", stats={"stamina": 89}),
        "Overlap_Speed_FB": guess_phys_profile("RB", stats={"speed": 90}),
        "Anchor_DMF": "Enforcer_CB",
        "BoxToBox_CM": guess_phys_profile("CMF", stats={"stamina": 90}),
        "Veteran_Orchestrator": guess_phys_profile("CMF", age=32, stats={"low_pass": 88}),
        "Agile_AMF": guess_phys_profile("AMF", height=174, stats={"dribbling": 87, "balance": 88}),
        "Fragile_Playmaker": guess_phys_profile("AMF", stats={"injury_resistance": 1}),
        "Speed_Winger": guess_phys_profile("RWF", stats={"speed": 92}),
        "Low_Gravity_Winger": guess_phys_profile("LWF", height=170, stats={"dribbling": 90, "balance": 91}),
        "Target_CF": guess_phys_profile("CF", height=193, stats={"physical_contact": 90}),
        "Channel_Runner_CF": guess_phys_profile("CF", stats={"speed": 89}),
    }
    return {
        "schema_version": "1.1",
        "roles": archetypes,
        "player_types": subtypes,
    }


def suggest_p3_roles(p1_roles: bytes) -> Tuple[bytes, str]:
    """
    Derive an educated-guess attacking P3 role table (11 bytes) from P1.
    Always preserves GK count (==1) and guarantees role_key(p3) != role_key(p1).
    """
    arr = list(p1_roles)
    orig_key = role_key_from_bytes(p1_roles)
    label = guess_formation_label(p1_roles)

    def idx_of(code: int) -> Optional[int]:
        for i, v in enumerate(arr):
            if v == code:
                return i
        return None

    def count_of(*codes: int) -> int:
        return sum(1 for v in arr if v in codes)

    def change(i: int, new_code: int, rule: str) -> Tuple[bytes, str]:
        old_code = arr[i]
        arr[i] = new_code
        return bytes(arr), f"{rule} ({ROLE_NAME[old_code]}->{ROLE_NAME[new_code]})"

    # 1. Back-5 wingback push: LB/RB -> LMF/RMF
    if count_of(1) >= 3 and idx_of(2) is not None and idx_of(3) is not None:
        i_lb, i_rb = idx_of(2), idx_of(3)
        arr[i_lb] = 6
        arr[i_rb] = 7
        if role_key_from_bytes(bytes(arr)) != orig_key:
            return bytes(arr), "5-back wingbacks push up (LB/RB->LMF/RMF)"
        arr = list(p1_roles)

    # 2. Classic wide midfield push: LMF+RMF -> LWF+RWF (4-4-2 / 4-2-3-1 / 3-5-2 / 4-5-1)
    if idx_of(6) is not None and idx_of(7) is not None:
        i_l, i_r = idx_of(6), idx_of(7)
        arr[i_l] = 9
        arr[i_r] = 10
        if role_key_from_bytes(bytes(arr)) != orig_key:
            return bytes(arr), f"{label} wide push (LMF/RMF->LWF/RWF)"
        arr = list(p1_roles)

    # 3. 4-3-3 / 3-midfield: push one CMF -> AMF
    if count_of(5) >= 2 and idx_of(5) is not None:
        return change(idx_of(5), 8, f"{label} midfield advance")

    # 4. Double-pivot DMF -> CMF (or DMF -> AMF if only 1 DMF and no AMF)
    if count_of(4) >= 2 and idx_of(4) is not None:
        return change(idx_of(4), 5, f"{label} double-pivot release")

    if idx_of(4) is not None and count_of(8) == 0:
        return change(idx_of(4), 8, f"{label} pivot push to AMF")

    # 5. Single wide midfielder -> winger
    if idx_of(6) is not None:
        return change(idx_of(6), 9, f"{label} left flank advance")
    if idx_of(7) is not None:
        return change(idx_of(7), 10, f"{label} right flank advance")

    # 6. Fallback promotion chain (deepest non-GK field player one tier up)
    chain = [
        (4, 5), (5, 8), (8, 11), (11, 12),
        (6, 9), (7, 10), (2, 6), (3, 7),
        (9, 11), (10, 11), (1, 4),
    ]
    for src, dst in chain:
        i = idx_of(src)
        if i is not None:
            return change(i, dst, f"{label} fallback attack shift")

    # Last resort (virtually impossible for valid 11-player XI)
    for i, v in enumerate(arr):
        if v != 0:
            new_v = 12 if v != 12 else 11
            return change(i, new_v, f"{label} emergency distinct shift")
    return bytes(arr), "unchanged"


def prompt_user_choice(equal_teams: List[Dict]) -> str:
    print()
    print("=" * 72)
    print(f"CAVEAT: Found {len(equal_teams)} team(s) where P1 == P3 in this EDIT file.")
    print("  Without distinct P1 and P3 formations, FreeHeartEngine skips")
    print("  P1<->P3 preset switching for those teams.")
    print("  All other FHE systems (mentality levels, adaptive dynamics,")
    print("  radar, and duel logic) still work normally.")
    print("=" * 72)
    preview = equal_teams[:12]
    for t in preview:
        print(f"  - [{t['team_id']:>4}] {t['name']:<28} P1=P3={t['p1_label']} ({t['p1_key']})")
    if len(equal_teams) > len(preview):
        print(f"  ... and {len(equal_teams) - len(preview)} more (see report.json)")
    print()
    print("Choose how to handle these P1 == P3 teams:")
    print("  [1] Go with the caveat (leave EDIT untouched; skip those teams in presets.txt)")
    print("  [2] Apply educated-guess P3 from P1 formation/composition (updates EDIT + presets.txt)")
    while True:
        try:
            ans = input("Enter 1 or 2 [1]: ").strip()
        except EOFError:
            ans = "1"
        if ans in ("", "1"):
            return "caveat"
        if ans == "2":
            return "guess"
        print("Please enter 1 or 2.")


def convert_edit(
    *,
    edit_path: Path,
    out_dir: Path,
    mode: str = "ask",
    key_path: Optional[Path] = None,
    decrypter_path: Optional[Path] = None,
    out_edit: Optional[Path] = None,
    in_place: bool = False,
    default_ovr: int = 75,
    players_json: Optional[Path] = None,
) -> Dict:
    decrypter = find_decrypter(decrypter_path)
    edit_path = edit_path.resolve()
    if not edit_path.exists():
        raise FileNotFoundError(f"EDIT file not found: {edit_path}")
    out_dir = out_dir.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    print("=== FHE EDIT Converter ===")
    print(f"Input EDIT : {edit_path}")
    print(f"Decrypter  : {decrypter}")
    print(f"Output dir : {out_dir}")

    with tempfile.TemporaryDirectory(prefix="fhe_conv_") as td:
        dec_dir = Path(td) / "dec"
        game_tag, used_key = decrypt_edit(edit_path, dec_dir, decrypter, key_path)
        print(f"Decrypted  : {game_tag} (key={'FL_key/custom' if used_key else 'none/Steam'})")

        orig_edit_bytes = edit_path.read_bytes()
        data = bytearray((dec_dir / "data.dat").read_bytes())
        names = read_team_names(data)
        tac_offs = read_tactics_offsets(data)
        print(f"Parsed     : {len(names)} named teams, {len(tac_offs)} tactics entries")

        ok_teams: List[Dict] = []
        equal_teams: List[Dict] = []
        invalid_teams: List[Dict] = []

        for tid in sorted(tac_offs):
            off = tac_offs[tid]
            nm = names.get(tid, f"Team {tid}")
            r1 = bytes(data[off + OFF_P1_ROLES : off + OFF_P1_ROLES + 11])
            r3 = bytes(data[off + OFF_P3_ROLES : off + OFF_P3_ROLES + 11])
            k1 = role_key_from_bytes(r1)
            k3 = role_key_from_bytes(r3)
            rec = {
                "team_id": tid,
                "name": nm,
                "offset": off,
                "p1_roles": r1,
                "p3_roles": r3,
                "p1_key": k1,
                "p3_key": k3,
                "p1_label": guess_formation_label(r1) if k1 else "invalid",
                "p3_label": guess_formation_label(r3) if k3 else "invalid",
            }
            if not k1 or not k3:
                invalid_teams.append(rec)
            elif k1 == k3:
                equal_teams.append(rec)
            else:
                ok_teams.append(rec)

        print(f"Scan result: P1!=P3={len(ok_teams)} | P1==P3={len(equal_teams)} | invalid={len(invalid_teams)}")

        chosen_mode = mode
        if equal_teams and mode == "ask":
            chosen_mode = prompt_user_choice(equal_teams)
        elif not equal_teams:
            chosen_mode = "caveat"

        guessed_count = 0
        guessed_sliders_count = 0
        report_teams: List[Dict] = []
        phys_team_map: Dict[str, str] = {}
        preset_lines = [
            f"; Auto-generated by FHE_Edit_Converter ({game_tag}, mode={chosen_mode})",
        ]
        teams_lines = [
            f"; Auto-generated by FHE_Edit_Converter ({game_tag})",
            "; Format: TeamID = ProfileID, OVR, SupportRange, Compactness, DefLine, AtkStyle, DefStyle, Pressing, AtkArea",
        ]

        # Build lookup for fast iteration
        ok_map = {r["team_id"]: r for r in ok_teams}
        eq_map = {r["team_id"]: r for r in equal_teams}
        inv_map = {r["team_id"]: r for r in invalid_teams}

        for tid in sorted(tac_offs):
            off = tac_offs[tid]
            nm = names.get(tid, f"Team {tid}")
            raw_s1 = read_preset_sliders(data, off, 0)
            raw_s3 = read_preset_sliders(data, off, 2)
            r1_bytes = bytes(data[off + OFF_P1_ROLES : off + OFF_P1_ROLES + 11])
            s, p1_was_guessed = infer_p1_sliders_from_roles(r1_bytes, raw_s1) if chosen_mode == "guess" else (raw_s1, False)
            prof = infer_profile_id(s)
            phys_team_map[nm] = infer_team_phys_style(s, prof)
            if p1_was_guessed:
                write_preset_sliders(data, off, 0, s)
                guessed_sliders_count += 1
            teams_lines.append(
                f"{tid}={prof},{default_ovr},{s['support_range']},{s['compactness']},{s['def_line']},"
                f"{s['atk_style']},{s['def_style']},{s['pressing']},{s['atk_area']}"
            )

            if tid in ok_map:
                rec = ok_map[tid]
                if chosen_mode == "guess" and (p1_was_guessed or raw_s3 == raw_s1):
                    write_preset_sliders(data, off, 2, suggest_p3_sliders(s, rec["p1_roles"], rec["p3_roles"]))
                    guessed_sliders_count += 1
                preset_lines.append(f"{tid}={rec['p1_label']},{rec['p3_label']},{rec['p1_key']},{rec['p3_key']}")
                report_teams.append({
                    "team_id": tid,
                    "name": nm,
                    "status": "ok",
                    "profile_id": prof,
                    "phys_style": phys_team_map[nm],
                    "p1_label": rec["p1_label"],
                    "p3_label": rec["p3_label"],
                    "p1_key": rec["p1_key"],
                    "p3_key": rec["p3_key"],
                })
            elif tid in eq_map:
                rec = eq_map[tid]
                if chosen_mode == "guess":
                    new_r3, rule = suggest_p3_roles(rec["p1_roles"])
                    new_k3 = role_key_from_bytes(new_r3)
                    new_lbl = guess_formation_label(new_r3)
                    if new_k3 and new_k3 != rec["p1_key"]:
                        data[off + OFF_P3_ROLES : off + OFF_P3_ROLES + 11] = new_r3
                        write_preset_sliders(data, off, 2, suggest_p3_sliders(s, rec["p1_roles"], new_r3))
                        preset_lines.append(f"{tid}={rec['p1_label']},{new_lbl},{rec['p1_key']},{new_k3}")
                        guessed_count += 1
                        report_teams.append({
                            "team_id": tid,
                            "name": nm,
                            "status": "p1_eq_p3_guessed",
                            "profile_id": prof,
                            "phys_style": phys_team_map[nm],
                            "p1_label": rec["p1_label"],
                            "old_p3_label": rec["p3_label"],
                            "new_p3_label": new_lbl,
                            "p1_key": rec["p1_key"],
                            "new_p3_key": new_k3,
                            "rule": rule,
                        })
                    else:
                        report_teams.append({
                            "team_id": tid,
                            "name": nm,
                            "status": "p1_eq_p3_kept_caveat",
                            "profile_id": prof,
                            "phys_style": phys_team_map[nm],
                            "p1_label": rec["p1_label"],
                            "p1_key": rec["p1_key"],
                        })
                else:
                    report_teams.append({
                        "team_id": tid,
                        "name": nm,
                        "status": "p1_eq_p3_kept_caveat",
                        "profile_id": prof,
                        "phys_style": phys_team_map[nm],
                        "p1_label": rec["p1_label"],
                        "p1_key": rec["p1_key"],
                    })
            else:
                report_teams.append({
                    "team_id": tid,
                    "name": nm,
                    "status": "invalid",
                    "profile_id": prof,
                    "phys_style": phys_team_map[nm],
                })

        teams_path = out_dir / "teams.txt"
        presets_path = out_dir / "presets.txt"
        phys_teams_path = out_dir / "phys_team_profiles.json"
        phys_teams_v2_path = out_dir / "teams.json"
        phys_types_path = out_dir / "phys_player_archetypes.json"
        teams_path.write_text("\n".join(teams_lines) + "\n", encoding="utf-8")
        presets_path.write_text("\n".join(preset_lines) + "\n", encoding="utf-8")
        phys_teams_path.write_text(json.dumps({"schema_version": "1.1", "teams": phys_team_map}, indent=2), encoding="utf-8")
        phys_teams_v2_path.write_text(
            json.dumps(
                {
                    "schema_version": "2.0",
                    "notes": f"Auto-generated from {edit_path.name} by FHE_Edit_Converter ({game_tag}, mode={chosen_mode}).",
                    "teams": {nm: {"style": st} for nm, st in phys_team_map.items()},
                },
                indent=2,
            ),
            encoding="utf-8",
        )
        phys_types_path.write_text(json.dumps(build_player_type_table(), indent=2), encoding="utf-8")

        players_guessed_n = 0
        if players_json and Path(players_json).exists():
            src_players = json.loads(Path(players_json).read_text(encoding="utf-8"))
            items = src_players.get("players", src_players)
            guessed_players = {}
            if isinstance(items, dict):
                for pname, info in items.items():
                    if isinstance(info, dict):
                        if info.get("archetype") and not (info.get("pos") or info.get("position") or info.get("role")):
                            arch = info["archetype"]
                        else:
                            arch = guess_phys_profile(
                                info.get("pos") or info.get("position") or info.get("role") or "CMF",
                                height=info.get("height"),
                                weight=info.get("weight"),
                                age=info.get("age"),
                                stats=info.get("stats") or info,
                            )
                        guessed_players[pname] = {"archetype": arch, "overrides": info.get("overrides", {})}
                        players_guessed_n += 1
            pg_path = out_dir / "players_guessed.json"
            pg_path.write_text(json.dumps({"schema_version": "1.1", "players": guessed_players}, indent=2), encoding="utf-8")
            print(f"Wrote      : {pg_path} ({players_guessed_n} players classified)")

        saved_edit = None
        if chosen_mode == "guess" and (guessed_count > 0 or guessed_sliders_count > 0):
            packed = pack_edit(orig_edit_bytes, dec_dir, bytes(data))
            ts = datetime.now().strftime("%Y%m%d-%H%M%S")
            if in_place:
                bak = edit_path.with_name(f"{edit_path.name}.bak-{ts}")
                shutil.copy2(edit_path, bak)
                print(f"Backup     : {bak}")
                target_edit = edit_path
            elif out_edit:
                target_edit = Path(out_edit).resolve()
            else:
                target_edit = out_dir / edit_path.name
            target_edit.parent.mkdir(parents=True, exist_ok=True)
            target_edit.write_bytes(packed)
            verify_roundtrip(target_edit, bytes(data), decrypter, used_key)
            saved_edit = str(target_edit)
            print(f"Saved EDIT : {target_edit} ({len(packed)} B, round-trip verified OK)")

        report = {
            "edit": str(edit_path),
            "game": game_tag,
            "mode": chosen_mode,
            "counts": {
                "total_tactics": len(tac_offs),
                "ok_p1_ne_p3": len(ok_teams),
                "p1_eq_p3_found": len(equal_teams),
                "p1_eq_p3_guessed": guessed_count,
                "sliders_guessed": guessed_sliders_count,
                "players_phys_guessed": players_guessed_n,
                "invalid": len(invalid_teams),
                "teams_txt_entries": len(teams_lines) - 2,
                "presets_txt_entries": len(preset_lines) - 1,
            },
            "saved_edit": saved_edit,
            "teams": report_teams,
        }
        report_path = out_dir / "report.json"
        report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")

        print(f"Wrote      : {teams_path} ({report['counts']['teams_txt_entries']} teams)")
        print(f"Wrote      : {presets_path} ({report['counts']['presets_txt_entries']} presets)")
        print(f"Wrote      : {report_path}")
        if equal_teams and chosen_mode == "caveat":
            print(f"Note       : {len(equal_teams)} P1==P3 team(s) left untouched (caveat mode).")
        return report


def main() -> int:
    ap = argparse.ArgumentParser(description="Convert any PES 2021 / FL / UML EDIT00000000 into FHE teams.txt + presets.txt.")
    ap.add_argument("--edit", required=True, help="Path to EDIT00000000 file")
    ap.add_argument("--out-dir", default=None, help="Output folder (default: ./out_<timestamp>)")
    ap.add_argument("--mode", choices=["ask", "caveat", "guess"], default="ask",
                    help="How to handle P1==P3 teams: ask (interactive), caveat (leave EDIT untouched), guess (generate distinct attacking P3)")
    ap.add_argument("--key", default=None, help="Optional master key (auto-detects FL_key.bin vs keyless Steam)")
    ap.add_argument("--decrypter", default=None, help="Optional path to decrypter21.exe")
    ap.add_argument("--out-edit", default=None, help="Output EDIT path when mode=guess")
    ap.add_argument("--in-place", action="store_true", help="Overwrite --edit (with dated .bak backup) when mode=guess")
    ap.add_argument("--default-ovr", type=int, default=75, help="Fallback OVR value written to teams.txt (default: 75)")
    ap.add_argument("--players-json", default=None, help="Optional player JSON to classify into PhysProfile players_guessed.json")
    args = ap.parse_args()

    ts = datetime.now().strftime("%Y%m%d-%H%M%S")
    out_dir = Path(args.out_dir) if args.out_dir else (_THIS_DIR / f"out_{ts}")
    convert_edit(
        edit_path=Path(args.edit),
        out_dir=out_dir,
        mode=args.mode,
        key_path=Path(args.key).resolve() if args.key else None,
        decrypter_path=Path(args.decrypter).resolve() if args.decrypter else None,
        out_edit=Path(args.out_edit).resolve() if args.out_edit else None,
        in_place=args.in_place,
        default_ovr=args.default_ovr,
        players_json=Path(args.players_json).resolve() if args.players_json else None,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

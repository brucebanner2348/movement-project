"""PES 2021 / SP Football Life EDIT00000000 decrypt, parse, patch, verify & pack."""

from __future__ import annotations

import os
import shutil
import struct
import subprocess
import sys
import tempfile
from array import array
from pathlib import Path
from typing import Dict, List, Optional, Tuple

# Verified PES 2021 / FL26 / FL27 decrypted data.dat layout
TACTICS_START = 0xA09880
TACTICS_ENTRY_SIZE = 628   # 0x274
TACTICS_PRESET_STRIDE = 160  # 0xA0
TACTICS_MAX_TEAMS = 760

# Preset-relative slider byte offsets (0-based from preset start)
OFF_ATK_STYLE = 103     # 0=Counter Attack, 1=Possession Game
OFF_ATK_AREA = 105      # 0=Wide, 1=Center
OFF_DEF_STYLE = 107     # 0=Frontline Pressure, 1=All-Out Defence
OFF_PRESSING = 109      # 0=Aggressive, 1=Conservative
OFF_SUPPORT_RANGE = 144 # 1..10
OFF_DEF_LINE = 146      # 1..10
OFF_COMPACTNESS = 147   # 1..10

# Preset formation role byte blocks (11 role codes followed by 11*(x,y))
OFF_P1_ROLES = 4
OFF_P2_ROLES = 164
OFF_P3_ROLES = 324

TEAM_NAME_STRIDE = 588  # 0x24C
TEAM_NAME_OFFSET = 104  # 70-byte UTF-8 name starting at +104


def _rol32(x: int, b: int) -> int:
    return ((x << b) | (x >> (32 - b))) & 0xFFFFFFFF


def _mt19937_u32_stream(init_key: List[int], count: int) -> array:
    """Pure-Python MT19937 matching numpy.random.RandomState(u32_seed).randint(0, 2**32, count, uint32)."""
    n_state, m_state = 624, 397
    matrix_a = 0x9908B0DF
    upper_mask = 0x80000000
    lower_mask = 0x7FFFFFFF
    mask32 = 0xFFFFFFFF

    mt = [0] * n_state
    mt[0] = 19650218
    for mti in range(1, n_state):
        prev = mt[mti - 1]
        mt[mti] = (1812433253 * (prev ^ (prev >> 30)) + mti) & mask32

    i, j = 1, 0
    key_len = len(init_key)
    k = n_state if n_state > key_len else key_len
    for _ in range(k):
        prev = mt[i - 1]
        mt[i] = ((mt[i] ^ ((prev ^ (prev >> 30)) * 1664525)) + init_key[j] + j) & mask32
        i += 1
        j += 1
        if i >= n_state:
            mt[0] = mt[n_state - 1]
            i = 1
        if j >= key_len:
            j = 0
    for _ in range(n_state - 1):
        prev = mt[i - 1]
        mt[i] = ((mt[i] ^ ((prev ^ (prev >> 30)) * 1566083941)) - i) & mask32
        i += 1
        if i >= n_state:
            mt[0] = mt[n_state - 1]
            i = 1
    mt[0] = 0x80000000

    out = array("I", [0]) * count
    idx = n_state
    for o in range(count):
        if idx >= n_state:
            for kk in range(n_state - m_state):
                y = (mt[kk] & upper_mask) | (mt[kk + 1] & lower_mask)
                mt[kk] = mt[kk + m_state] ^ (y >> 1) ^ (matrix_a if (y & 1) else 0)
            for kk in range(n_state - m_state, n_state - 1):
                y = (mt[kk] & upper_mask) | (mt[kk + 1] & lower_mask)
                mt[kk] = mt[kk + (m_state - n_state)] ^ (y >> 1) ^ (matrix_a if (y & 1) else 0)
            y = (mt[n_state - 1] & upper_mask) | (mt[0] & lower_mask)
            mt[n_state - 1] = mt[m_state - 1] ^ (y >> 1) ^ (matrix_a if (y & 1) else 0)
            idx = 0
        y = mt[idx]
        idx += 1
        y ^= (y >> 11)
        y ^= (y << 7) & 0x9D2C5680
        y ^= (y << 15) & 0xEFC60000
        y ^= (y >> 18)
        out[o] = y & mask32
    return out


def _decrypt_with_exe(decrypter: Path, edit_path: Path, out_dir: Path, key_path: Optional[Path]) -> bool:
    out_dir.mkdir(parents=True, exist_ok=True)
    cmd = [str(decrypter.resolve()), str(edit_path.resolve()), str(out_dir.resolve())]
    if key_path is not None:
        cmd.append(str(key_path.resolve()))
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
    return proc.returncode == 0 and (out_dir / "data.dat").exists() and (out_dir / "header.dat").exists()


def decrypt_edit(edit_path: Path, out_dir: Path, decrypter: Path, key_path: Optional[Path] = None) -> Tuple[str, Optional[Path]]:
    """Decrypt EDIT00000000 into out_dir. Auto-detects Steam (no key) vs FL (FL_key.bin)."""
    tools_dir = decrypter.parent
    default_fl_key = tools_dir / "FL_key.bin"

    attempts: List[Tuple[str, Optional[Path]]] = []
    if key_path is not None:
        attempts.append(("custom-key", key_path))
    else:
        # Try FL key and keyless (Steam PES 2021)
        if default_fl_key.exists():
            attempts.append(("FL", default_fl_key))
        attempts.append(("Steam", None))

    for mode, kp in attempts:
        if out_dir.exists():
            shutil.rmtree(out_dir, ignore_errors=True)
        if _decrypt_with_exe(decrypter, edit_path, out_dir, kp):
            hdr = (out_dir / "header.dat").read_bytes()
            game_tag = hdr[176:212].split(b"\x00", 1)[0].decode("utf-8", errors="ignore").strip()
            return (game_tag or mode), kp

    raise RuntimeError(f"Failed to decrypt {edit_path}. Check --key (FL_key.bin for Football Life, none for Steam PES 2021).")


def pack_edit(original_edit_bytes: bytes, dec_dir: Path, data_dat: bytes) -> bytes:
    """Re-encrypt modified data.dat back into exact EDIT00000000 byte container."""
    hdr = (dec_dir / "header.dat").read_bytes()
    size, logo, desc, serial = struct.unpack_from("<4I", hdr, 64)
    offset = 320 + 208 + desc + logo
    if len(data_dat) != size:
        raise ValueError(f"data.dat length {len(data_dat)} != header size {size}")
    if len(original_edit_bytes) != offset + size + 2 * serial:
        raise ValueError(
            f"EDIT container length mismatch: {len(original_edit_bytes)} != {offset + size + 2 * serial}"
        )
    if size % 4 != 0:
        raise ValueError("data.dat size must be divisible by 4")

    lanes = struct.unpack("<40Q", (dec_dir / "encryptHeader.dat").read_bytes())
    seed64 = [lanes[c] ^ lanes[8 + c] ^ lanes[16 + c] ^ lanes[24 + c] ^ lanes[32 + c] ^ 2 for c in range(8)]
    seed_u32 = list(struct.unpack("<16I", struct.pack("<8Q", *seed64)))
    n_words = size // 4
    seq = _mt19937_u32_stream(seed_u32, n_words + 4)

    data = array("I")
    data.frombytes(data_dat)
    if sys.byteorder != "little":
        data.byteswap()
    for i in range(n_words):
        s4, s3, s2, s1, s0 = seq[i + 4], seq[i + 3], seq[i + 2], seq[i + 1], seq[i]
        data[i] ^= (
            s4
            ^ (((s3 << 19) | (s3 >> 13)) & 0xFFFFFFFF)
            ^ (((s2 << 26) | (s2 >> 6)) & 0xFFFFFFFF)
            ^ (((s1 << 5) | (s1 >> 27)) & 0xFFFFFFFF)
            ^ (((s0 << 22) | (s0 >> 10)) & 0xFFFFFFFF)
        )
    flags = (0, 17, 11, 7)
    rot_b = (22, 5, 26, 19)
    for i in range(4):
        for k in range(i, 4):
            a = sum(flags[k - i + 1 : k + 1]) % 32
            b = rot_b[k - i]
            sk = seq[k]
            data[i] ^= _rol32(sk, b) ^ _rol32(sk, a)
    if sys.byteorder != "little":
        data.byteswap()

    return original_edit_bytes[:offset] + data.tobytes() + original_edit_bytes[offset + size :]


def verify_roundtrip(out_edit_path: Path, expected_data_dat: bytes, decrypter: Path, key_path: Optional[Path]) -> None:
    """Re-decrypt output EDIT into a temp folder and assert byte-for-byte data.dat match."""
    with tempfile.TemporaryDirectory(prefix="fhe_verify_") as td:
        vdir = Path(td)
        if not _decrypt_with_exe(decrypter, out_edit_path, vdir, key_path):
            raise RuntimeError("Round-trip verification failed: output EDIT did not re-decrypt cleanly.")
        actual = (vdir / "data.dat").read_bytes()
        if actual != expected_data_dat:
            raise RuntimeError("Round-trip verification failed: re-decrypted data.dat differs from expected.")


def _detect_team_name_table(data: bytes) -> Optional[Tuple[int, int]]:
    """Locate team-name table (stride=588, name at +104) without hardcoding patch offset."""
    anchors = [b"FC Barcelona\x00", b"Paris Saint-Germain\x00", b"Real Madrid\x00", b"Manchester United\x00", b"Liverpool\x00"]
    for needle in anchors:
        pos = 0x800000
        while True:
            idx = data.find(needle, pos, min(len(data), 0xA00000))
            if idx == -1:
                break
            rec = idx - TEAM_NAME_OFFSET
            # Verify neighboring records have valid team_id & readable UTF-8 name
            ok = 0
            for step in (-2, -1, 1, 2):
                cand = rec + step * TEAM_NAME_STRIDE
                if 0 <= cand and cand + TEAM_NAME_OFFSET + 40 <= len(data):
                    tid = struct.unpack_from("<I", data, cand)[0]
                    nm = data[cand + TEAM_NAME_OFFSET : cand + TEAM_NAME_OFFSET + 40].split(b"\x00", 1)[0]
                    if 0 < tid < 100000 and len(nm) >= 2:
                        ok += 1
            if ok >= 3:
                first = rec
                while first - TEAM_NAME_STRIDE >= 0:
                    tid = struct.unpack_from("<I", data, first - TEAM_NAME_STRIDE)[0]
                    if 0 < tid < 100000:
                        first -= TEAM_NAME_STRIDE
                    else:
                        break
                last = rec
                while last + TEAM_NAME_STRIDE + TEAM_NAME_STRIDE <= len(data):
                    tid = struct.unpack_from("<I", data, last + TEAM_NAME_STRIDE)[0]
                    if 0 < tid < 100000:
                        last += TEAM_NAME_STRIDE
                    else:
                        break
                count = (last - first) // TEAM_NAME_STRIDE + 1
                return first, count
            pos = idx + 1
    return None


def read_team_names(data: bytes) -> Dict[int, str]:
    found = _detect_team_name_table(data)
    if not found:
        return {}
    first, count = found
    out: Dict[int, str] = {}
    for i in range(count):
        off = first + i * TEAM_NAME_STRIDE
        tid = struct.unpack_from("<I", data, off)[0]
        raw = data[off + TEAM_NAME_OFFSET : off + TEAM_NAME_OFFSET + 70].split(b"\x00", 1)[0]
        name = raw.decode("utf-8", errors="ignore").strip()
        if tid and name:
            out[tid] = name
    return out


def read_tactics_offsets(data: bytes) -> Dict[int, int]:
    """Return {team_id: byte_offset} for all valid entries in the GamePlan table."""
    out: Dict[int, int] = {}
    for i in range(TACTICS_MAX_TEAMS):
        off = TACTICS_START + i * TACTICS_ENTRY_SIZE
        if off + TACTICS_ENTRY_SIZE > len(data):
            break
        tid = struct.unpack_from("<I", data, off)[0]
        if 0 < tid < 100000 and tid not in out:
            out[tid] = off
    return out


def read_preset_sliders(data: bytes, team_off: int, preset_idx: int = 0) -> Dict[str, int]:
    p = team_off + preset_idx * TACTICS_PRESET_STRIDE
    return {
        "atk_style": data[p + OFF_ATK_STYLE],
        "atk_area": data[p + OFF_ATK_AREA],
        "def_style": data[p + OFF_DEF_STYLE],
        "pressing": data[p + OFF_PRESSING],
        "support_range": data[p + OFF_SUPPORT_RANGE],
        "def_line": data[p + OFF_DEF_LINE],
        "compactness": data[p + OFF_COMPACTNESS],
    }


def write_preset_sliders(buf: bytearray, team_off: int, preset_idx: int, sliders: Dict[str, int]) -> None:
    p = team_off + preset_idx * TACTICS_PRESET_STRIDE
    buf[p + OFF_ATK_STYLE] = max(0, min(1, int(sliders["atk_style"])))
    buf[p + OFF_ATK_AREA] = max(0, min(1, int(sliders["atk_area"])))
    buf[p + OFF_DEF_STYLE] = max(0, min(1, int(sliders["def_style"])))
    buf[p + OFF_PRESSING] = max(0, min(1, int(sliders["pressing"])))
    buf[p + OFF_SUPPORT_RANGE] = max(1, min(10, int(sliders["support_range"])))
    buf[p + OFF_DEF_LINE] = max(1, min(10, int(sliders["def_line"])))
    buf[p + OFF_COMPACTNESS] = max(1, min(10, int(sliders["compactness"])))


def role_key_from_bytes(roles11: bytes) -> Optional[str]:
    if len(roles11) != 11 or any(v > 12 for v in roles11):
        return None
    if list(roles11).count(0) != 1:
        return None
    return "".join(f"{v:x}" for v in sorted(roles11))


def guess_formation_label(roles11: bytes) -> str:
    """Rough label from 11 PES role codes (0=GK,1=CB,2=LB,3=RB,4=DMF,5=CMF,6=LMF,7=RMF,8=AMF,9=LWF,10=RWF,11=SS,12=CF)."""
    if len(roles11) != 11:
        return "custom"
    defs = sum(1 for r in roles11 if r in (1, 2, 3))
    dm = sum(1 for r in roles11 if r in (4,))
    mid = sum(1 for r in roles11 if r in (5, 6, 7))
    am = sum(1 for r in roles11 if r in (8,))
    fwd = sum(1 for r in roles11 if r in (9, 10, 11, 12))
    if dm and am and fwd:
        parts = [defs, dm, mid, am, fwd]
    elif am:
        parts = [defs, mid, am, fwd]
    elif dm and defs == 4 and fwd == 3:
        parts = [defs, dm + mid, fwd]
    else:
        parts = [defs, dm + mid, fwd]
    return "-".join(str(x) for x in parts if x > 0)


def export_fhe_presets_txt(data: bytes, tactics_offs: Dict[int, int], out_path: Path) -> int:
    lines = ["; Auto-generated from user EDIT00000000 by FHE_Edit_Tactics_Sync"]
    count = 0
    for tid in sorted(tactics_offs):
        off = tactics_offs[tid]
        r1 = data[off + OFF_P1_ROLES : off + OFF_P1_ROLES + 11]
        r3 = data[off + OFF_P3_ROLES : off + OFF_P3_ROLES + 11]
        k1 = role_key_from_bytes(r1)
        k3 = role_key_from_bytes(r3)
        if k1 and k3 and k1 != k3:
            lines.append(f"{tid}={guess_formation_label(r1)},{guess_formation_label(r3)},{k1},{k3}")
            count += 1
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return count


def export_fhe_teams_txt(
    data: bytes,
    tactics_offs: Dict[int, int],
    profile_map: Dict[int, int],
    ovr_map: Dict[int, int],
    out_path: Path,
) -> int:
    lines = [
        "; Auto-generated from synced EDIT00000000 by FHE_Edit_Tactics_Sync",
        "; Format: TeamID = ProfileID, OVR, SupportRange, Compactness, DefLine, AtkStyle, DefStyle, Pressing, AtkArea",
    ]
    count = 0
    for tid in sorted(tactics_offs):
        s = read_preset_sliders(data, tactics_offs[tid], 0)
        prof = profile_map.get(tid, 3)
        ovr = ovr_map.get(tid, 75)
        lines.append(
            f"{tid}={prof},{ovr},{s['support_range']},{s['compactness']},{s['def_line']},"
            f"{s['atk_style']},{s['def_style']},{s['pressing']},{s['atk_area']}"
        )
        count += 1
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return count

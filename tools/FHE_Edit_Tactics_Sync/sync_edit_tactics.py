#!/usr/bin/env python3
"""
FHE Edit Tactics Sync
---------------------
Drop in ANY PES 2021 or SP Football Life EDIT00000000 file and sync team tactics
from real online match data for any patch, season, or date window.

Usage:
  Double-click FHE_Edit_Tactics_Sync.exe (or drag-and-drop EDIT00000000 onto it) -> GUI mode
  CLI mode:
    FHE_Edit_Tactics_Sync.exe --edit EDIT00000000 --season 2025 --leagues top5
    FHE_Edit_Tactics_Sync.exe --edit EDIT00000000 --since 2024-08-01 --until 2025-05-31 --leagues euro
"""

from __future__ import annotations

import argparse
import csv
import json
import shutil
import sys
import tempfile
import threading
from datetime import datetime
from pathlib import Path
from typing import Callable, Dict, List, Optional

# Only use local Codex fallback when running unfrozen from source on the dev PC
if not getattr(sys, "frozen", False):
    _BUNDLED_LIB = Path(r"C:\Users\Happylilhooman\Documents\Codex\2026-12-16\i-am-a-pes-2021-modder\work\formationlib")
    if _BUNDLED_LIB.exists() and str(_BUNDLED_LIB) not in sys.path:
        sys.path.insert(0, str(_BUNDLED_LIB))

from edit_io import (
    decrypt_edit,
    export_fhe_presets_txt,
    export_fhe_teams_txt,
    pack_edit,
    read_preset_sliders,
    read_tactics_offsets,
    read_team_names,
    verify_roundtrip,
    write_preset_sliders,
)
from providers import ESPNFootballProvider, LEAGUE_GROUPS
from tactics_model import aggregate_match_stats, compute_sliders


def app_dir() -> Path:
    """Writable folder next to the executable (or source folder in dev mode)."""
    if getattr(sys, "frozen", False):
        return Path(sys.executable).resolve().parent
    return Path(__file__).resolve().parent


def resource_dir() -> Path:
    """Read-only folder containing bundled tools/ (PyInstaller _MEIPASS or source folder)."""
    if getattr(sys, "frozen", False) and hasattr(sys, "_MEIPASS"):
        return Path(sys._MEIPASS)
    return Path(__file__).resolve().parent


def find_decrypter() -> Path:
    cand = resource_dir() / "tools" / "decrypter21.exe"
    if cand.exists():
        return cand
    return app_dir() / "tools" / "decrypter21.exe"


def resolve_leagues(spec: str) -> List[str]:
    key = spec.strip().lower()
    if key in LEAGUE_GROUPS:
        return LEAGUE_GROUPS[key]
    return [x.strip() for x in spec.split(",") if x.strip()]


def run_sync(
    *,
    edit_path: Path,
    season: int = 2025,
    leagues_spec: str = "top5",
    since: Optional[str] = None,
    until: Optional[str] = None,
    max_matches: int = 10,
    min_matches: int = 2,
    teams_filter: Optional[str] = None,
    p3_line_bump: int = 1,
    key_path: Optional[Path] = None,
    out_edit: Optional[Path] = None,
    in_place: bool = False,
    export_fhe_db: Optional[Path] = None,
    report_path: Optional[Path] = None,
    dry_run: bool = False,
    log_fn: Callable[[str], None] = print,
    progress_fn: Optional[Callable[[int, int, str], None]] = None,
    stop_event: Optional[threading.Event] = None,
) -> Dict:
    """Run full EDIT sync pipeline. Safe for both CLI and GUI worker threads."""
    decrypter = find_decrypter()
    if not decrypter.exists():
        raise FileNotFoundError(f"Missing bundled decrypter21.exe at {decrypter}")

    edit_path = edit_path.resolve()
    if not edit_path.exists():
        raise FileNotFoundError(f"EDIT file not found: {edit_path}")

    leagues = resolve_leagues(leagues_spec)
    if not leagues:
        raise ValueError("No valid league codes specified.")

    filt = [t.strip().lower() for t in (teams_filter or "").split(",") if t.strip()] or None
    root = app_dir()

    log_fn("=== FHE Edit Tactics Sync ===")
    log_fn(f"Input EDIT : {edit_path}")
    log_fn(f"Season     : {season}  window={since or 'any'}..{until or 'any'}  max_matches={max_matches}")
    log_fn(f"Leagues    : {', '.join(leagues)}")

    with tempfile.TemporaryDirectory(prefix="fhe_edit_") as td:
        dec_dir = Path(td) / "dec"
        game_tag, used_key = decrypt_edit(edit_path, dec_dir, decrypter, key_path)
        log_fn(f"Decrypted  : {game_tag} (key={'FL_key/custom' if used_key else 'none/Steam'})")

        orig_edit_bytes = edit_path.read_bytes()
        data = bytearray((dec_dir / "data.dat").read_bytes())
        names = read_team_names(data)
        tac_offs = read_tactics_offsets(data)
        log_fn(f"Parsed     : {len(names)} named teams, {len(tac_offs)} tactics entries")
        if not names:
            raise RuntimeError("Could not locate team-name table in data.dat.")

        provider = ESPNFootballProvider(root / "cache")
        log_fn("Loading online league catalogs...")
        espn_teams, norm_map = provider.build_team_index(leagues)
        log_fn(f"Catalog    : {len(espn_teams)} clubs indexed across {len(leagues)} leagues")

        targets = []
        for tid, off in sorted(tac_offs.items()):
            nm = names.get(tid, "")
            if not nm:
                continue
            if filt and not any(tok in nm.lower() for tok in filt):
                continue
            targets.append((tid, nm, off))

        total = len(targets)
        log_fn(f"Matching   : {total} candidate EDIT teams...")
        profile_map: Dict[int, int] = {}
        report_rows: List[Dict] = []
        updated = 0
        skipped_unmatched = 0
        skipped_few = 0
        cancelled = False

        for idx, (tid, nm, off) in enumerate(targets, 1):
            if stop_event and stop_event.is_set():
                log_fn("\n[STOPPED] Cancelled by user.")
                cancelled = True
                break
            if progress_fn:
                progress_fn(idx, total, nm)

            hit = provider.match_team(nm, espn_teams, norm_map)
            if not hit:
                skipped_unmatched += 1
                continue

            matches = provider.fetch_team_matches(
                hit["league"], hit["espn_id"], season, since or None, until or None, max_matches
            )
            if len(matches) < min_matches:
                skipped_few += 1
                log_fn(f"  [{idx}/{total}] {nm} -> {hit['name']} ({hit['league']}): only {len(matches)} matches, skipped")
                continue

            agg = aggregate_match_stats(matches)
            new_s, prof_id, why = compute_sliders(agg)
            old_s = read_preset_sliders(data, off, 0)
            profile_map[tid] = prof_id

            if not dry_run:
                write_preset_sliders(data, off, 0, new_s)
                p2 = dict(new_s)
                p2["def_line"] = max(1, new_s["def_line"] - 1)
                write_preset_sliders(data, off, 1, p2)
                p3 = dict(new_s)
                p3["def_line"] = min(10, new_s["def_line"] + max(0, p3_line_bump))
                write_preset_sliders(data, off, 2, p3)

            updated += 1
            log_fn(f"  [{idx}/{total}] {nm} -> {hit['name']} ({hit['league']}): {why}")
            report_rows.append({
                "team_id": tid,
                "edit_name": nm,
                "matched_name": hit["name"],
                "league": hit["league"],
                "profile_id": prof_id,
                "stats": agg,
                "old_p1": old_s,
                "new_p1": new_s,
                "reason": why,
            })

        log_fn(f"\nSummary: updated={updated}, unmatched={skipped_unmatched}, insufficient_matches={skipped_few}")

        ts = datetime.now().strftime("%Y%m%d-%H%M%S")
        rpath = Path(report_path) if report_path else (root / "out" / f"report_{season}_{ts}.json")
        rpath.parent.mkdir(parents=True, exist_ok=True)
        rpath.write_text(json.dumps({
            "edit": str(edit_path),
            "game": game_tag,
            "season": season,
            "since": since,
            "until": until,
            "leagues": leagues,
            "updated": updated,
            "cancelled": cancelled,
            "teams": report_rows,
        }, indent=2), encoding="utf-8")
        log_fn(f"Report     : {rpath}")

        csv_path = rpath.with_suffix(".csv")
        with csv_path.open("w", newline="", encoding="utf-8") as cf:
            w = csv.writer(cf)
            w.writerow(["TeamID", "EDIT_Name", "Matched", "League", "Matches", "Poss%", "PrimaryForm", "Old_SR/CM/DL", "New_SR/CM/DL", "Style", "Reason"])
            for r in report_rows:
                o, n = r["old_p1"], r["new_p1"]
                st = f"{'Poss' if n['atk_style'] else 'Cntr'}/{'Ctr' if n['atk_area'] else 'Wide'}/{'FLP' if n['def_style']==0 else 'AOD'}/{'Aggr' if n['pressing']==0 else 'Cons'}"
                w.writerow([
                    r["team_id"], r["edit_name"], r["matched_name"], r["league"], r["stats"]["matches"],
                    r["stats"]["possession_pct"], r["stats"].get("primary_formation") or "",
                    f"{o['support_range']}/{o['compactness']}/{o['def_line']}",
                    f"{n['support_range']}/{n['compactness']}/{n['def_line']}",
                    st, r["reason"],
                ])
        log_fn(f"CSV        : {csv_path}")

        if export_fhe_db and not cancelled:
            db_dir = Path(export_fhe_db)
            db_dir.mkdir(parents=True, exist_ok=True)
            np_cnt = export_fhe_presets_txt(bytes(data), tac_offs, db_dir / "presets.txt")
            nt_cnt = export_fhe_teams_txt(bytes(data), tac_offs, profile_map, {}, db_dir / "teams.txt")
            log_fn(f"FHE DB     : {db_dir} (teams.txt={nt_cnt}, presets.txt={np_cnt})")

        saved_edit_path = None
        if not dry_run and not cancelled and updated > 0:
            packed = pack_edit(orig_edit_bytes, dec_dir, bytes(data))
            if in_place:
                bak = edit_path.with_name(f"{edit_path.name}.bak-{ts}")
                shutil.copy2(edit_path, bak)
                log_fn(f"Backup     : {bak}")
                out_path = edit_path
            else:
                out_path = Path(out_edit).resolve() if out_edit else edit_path.with_name(f"{edit_path.name}.tactics-synced")
            out_path.parent.mkdir(parents=True, exist_ok=True)
            out_path.write_bytes(packed)
            verify_roundtrip(out_path, bytes(data), decrypter, used_key)
            saved_edit_path = str(out_path)
            log_fn(f"Saved EDIT : {out_path} ({len(packed)}B, round-trip verified OK)")
        elif dry_run:
            log_fn("Dry run complete — EDIT file untouched.")

        return {
            "game": game_tag,
            "updated": updated,
            "unmatched": skipped_unmatched,
            "insufficient": skipped_few,
            "cancelled": cancelled,
            "report": str(rpath),
            "csv": str(csv_path),
            "saved_edit": saved_edit_path,
        }


def run_cli(argv: List[str]) -> int:
    ap = argparse.ArgumentParser(description="Sync real-world online tactics into any PES 2021 / FL EDIT00000000.")
    ap.add_argument("--edit", required=True, help="Path to EDIT00000000 file")
    ap.add_argument("--key", default=None, help="Optional master key file (auto-uses tools/FL_key.bin for FL, none for Steam)")
    ap.add_argument("--season", type=int, default=2025, help="Season start year (e.g. 2025 = 2025/26, 2026 = 2026/27)")
    ap.add_argument("--since", default=None, help="Optional start date filter (YYYY-MM-DD)")
    ap.add_argument("--until", default=None, help="Optional end date filter (YYYY-MM-DD)")
    ap.add_argument("--matches", type=int, default=10, help="Max finished matches to sample per team (default: 10)")
    ap.add_argument("--min-matches", type=int, default=2, help="Minimum finished matches required to update a team (default: 2)")
    ap.add_argument("--leagues", default="top5", help="League group (top5, euro, all) or comma-separated ESPN codes")
    ap.add_argument("--teams", default=None, help="Optional comma-separated team name filter")
    ap.add_argument("--p3-line-bump", type=int, default=1, help="Add +N to Preset 3 defensive line (default: 1, max 10)")
    ap.add_argument("--out-edit", default=None, help="Output EDIT path (default: <edit>.tactics-synced)")
    ap.add_argument("--in-place", action="store_true", help="Overwrite --edit after saving a dated .bak backup")
    ap.add_argument("--export-fhe-db", default=None, help="Optional directory to write synced teams.txt + presets.txt")
    ap.add_argument("--report", default=None, help="Optional path for JSON report")
    ap.add_argument("--dry-run", action="store_true", help="Compute and report without writing a modified EDIT")
    args = ap.parse_args(argv)

    run_sync(
        edit_path=Path(args.edit),
        season=args.season,
        leagues_spec=args.leagues,
        since=args.since,
        until=args.until,
        max_matches=args.matches,
        min_matches=args.min_matches,
        teams_filter=args.teams,
        p3_line_bump=args.p3_line_bump,
        key_path=Path(args.key).resolve() if args.key else None,
        out_edit=Path(args.out_edit).resolve() if args.out_edit else None,
        in_place=args.in_place,
        export_fhe_db=Path(args.export_fhe_db).resolve() if args.export_fhe_db else None,
        report_path=Path(args.report).resolve() if args.report else None,
        dry_run=args.dry_run,
    )
    return 0


def main() -> int:
    # No args, or single drag-and-drop file path -> launch GUI
    args = sys.argv[1:]
    if not args:
        from app_gui import launch_gui
        launch_gui()
        return 0
    if len(args) == 1 and not args[0].startswith("-") and Path(args[0]).exists():
        from app_gui import launch_gui
        launch_gui(initial_edit=args[0])
        return 0
    return run_cli(args)


if __name__ == "__main__":
    raise SystemExit(main())

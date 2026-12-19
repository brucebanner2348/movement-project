# FHE Edit Tactics Sync

Drop in **any** PES 2021 or SP Football Life (`FL26` / `FL27`) `EDIT00000000` file, choose a **season** or **date window**, and automatically compute & inject real-world team tactics (`Support Range`, `Compactness`, `Defensive Line`, `Attacking Style`, `Attacking Area`, `Defensive Style`, `Pressing`) directly from online match statistics — plus export matching `teams.txt` and `presets.txt` for FreeHeartEngine.

## Data Sources
- **Primary (default):** Public ESPN Soccer API (`site.api.espn.com/apis/site/v2/sports/soccer/...`) — no API key, no CAPTCHA/Turnstile, works across historical and current seasons (`2019–2026+`) with local disk caching in `cache/`.
- **Optional helper:** `FotMobOptionalSSR` in `providers.py` supports polite reads of public SSR `__NEXT_DATA__` pages only when HTTP 200 is returned (it never bypasses anti-bot/Turnstile checks and automatically disables itself on `403`/`429`).

## Quick Start
1. **Drag & Drop:** Drag your `EDIT00000000` onto `Run_Tactics_Sync.bat`.
2. **CLI Examples:**
   ```powershell
   # Preview changes without modifying EDIT:
   python sync_edit_tactics.py --edit "EDIT00000000" --season 2025 --leagues top5 --dry-run

   # Sync a specific time period (e.g. 2023/24 season) and write a new EDIT + FHE database:
   python sync_edit_tactics.py --edit "EDIT00000000" --season 2023 --since 2023-08-01 --until 2024-05-31 --leagues euro --out-edit "EDIT_2324" --export-fhe-db "out\fhe_db"

   # Test on specific clubs quickly:
   python sync_edit_tactics.py --edit "EDIT00000000" --season 2025 --teams "Arsenal,Barcelona,Real Madrid,Paris Saint-Germain" --matches 6
   ```

## Safety Guarantees
- Never overwrites your input `EDIT00000000` unless `--in-place` is explicitly passed (and even then creates a dated `.bak-<timestamp>` first).
- Automatically re-decrypts every generated `EDIT` file in a temp directory and verifies byte-for-byte `data.dat` round-trip equality before finishing.
- Auto-detects Football Life (`tools\FL_key.bin`) vs Steam PES 2021 (no key), and dynamically locates the team-name table inside `data.dat`.
- Exports `report_<season>_<ts>.json` and `.csv` showing every club's old vs new sliders, sample size, formations, and exact statistical reasoning.

## Notes
- For `Steam PES 2021`, `EDIT00000000` uses no master key (omit `--key`).
- Requires Python 3.10+ with `numpy`, `requests`, `rapidfuzz`, `unidecode` (`pip install numpy requests rapidfuzz unidecode`).

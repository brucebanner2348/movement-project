"""Build standalone Windows FHE_Edit_Tactics_Sync.exe using uv venv + PyInstaller."""

from __future__ import annotations

import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
VENV = ROOT / ".build_venv"
DIST = ROOT / "dist"
BUILD = ROOT / "build"
EXE_NAME = "FHE_Edit_Tactics_Sync"


def run(cmd: list[str], cwd: Path = ROOT) -> None:
    print(">>", " ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=cwd, check=True)


def main() -> int:
    uv = shutil.which("uv")
    if not uv:
        raise RuntimeError("uv not found on PATH")

    if not (VENV / "Scripts" / "python.exe").exists():
        run([uv, "venv", str(VENV), "--python", "3.12"])

    py = str(VENV / "Scripts" / "python.exe")
    run([uv, "pip", "install", "--python", py, "pyinstaller", "numpy", "requests", "rapidfuzz", "unidecode"])

    # Build single-file standalone .exe (windowed=False so CLI stdout works cleanly, GUI launches when double-clicked!)
    # Actually use windowed=True? No: with --console=False CLI prints disappear. --console works for both CLI & GUI cleanly,
    # OR let's use --onefile --console so drag-and-drop AND CLI error output are always visible!
    run([
        py, "-m", "PyInstaller",
        "--noconfirm",
        "--clean",
        "--onefile",
        "--name", EXE_NAME,
        "--add-data", f"{ROOT / 'tools'};tools",
        "--hidden-import", "app_gui",
        "--hidden-import", "edit_io",
        "--hidden-import", "providers",
        "--hidden-import", "tactics_model",
        "--collect-submodules", "rapidfuzz",
        str(ROOT / "sync_edit_tactics.py"),
    ])

    exe_path = DIST / f"{EXE_NAME}.exe"
    assert exe_path.exists(), f"Build failed: {exe_path} missing"

    # Package clean shareable ZIP in dist/
    pkg_dir = DIST / f"{EXE_NAME}_v1.0"
    if pkg_dir.exists():
        shutil.rmtree(pkg_dir)
    pkg_dir.mkdir(parents=True)
    shutil.copy2(exe_path, pkg_dir / exe_path.name)
    shutil.copy2(ROOT / "README.md", pkg_dir / "README.md")

    zip_path = DIST / f"{EXE_NAME}_v1.0_Windows.zip"
    if zip_path.exists():
        zip_path.unlink()
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        for fp in pkg_dir.rglob("*"):
            if fp.is_file():
                zf.write(fp, fp.relative_to(DIST).as_posix())

    print(f"\nBUILD OK: {exe_path} ({exe_path.stat().st_size:,} bytes)")
    print(f"ZIP OK  : {zip_path} ({zip_path.stat().st_size:,} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

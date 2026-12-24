#!/usr/bin/env python3
"""Copy enabled custom FL27 Sider modules into this repository. Never deletes."""
import argparse, hashlib, json, re, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
DEST = "SiderAddons/modules"
# Refuse to publish files containing user paths or common access tokens.
PRIVATE = re.compile(rb"[A-Za-z]:\\{1,2}Users\\|/Users/|/home/\w+/|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def enabled_modules(ini):
    text = ini.read_text(encoding="utf-8-sig", errors="replace")
    return re.findall(r'^[ \t]*lua\.module[ \t]*=[ \t]*"([^"]+)"', text, re.M)


def git(*args):
    return subprocess.run(["git", "-C", str(REPO), *args], check=True,
                          capture_output=True, text=True).stdout.strip()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("sider_dir", type=Path, help="folder containing sider.ini and modules/")
    ap.add_argument("--dry-run", action="store_true", help="report only, write nothing")
    ap.add_argument("--commit", action="store_true", help="commit the synchronized files")
    ap.add_argument("--push", action="store_true", help="commit and push to origin main")
    a = ap.parse_args()

    ini, mods = a.sider_dir / "sider.ini", a.sider_dir / "modules"
    if not ini.is_file() or not mods.is_dir():
        sys.exit(f"Not a Sider folder (need sider.ini and modules/): {a.sider_dir}")
    cfg = json.loads((HERE / "manifest.json").read_text())

    custom, unreviewed = [], []
    for name in enabled_modules(ini):
        norm = name.replace("\\", "/")
        if norm in cfg["modules"]:
            custom.append(norm)
        elif norm.split("/")[0] not in cfg["standard_folders"] and norm not in cfg["standard_modules"]:
            unreviewed.append(name)

    report, plan, errors, inventory = [], [], [], []
    for order, name in enumerate(custom, 1):
        for rel in [name, *cfg["modules"][name]]:
            src, dst = mods / rel, REPO / DEST / rel
            if not src.is_file():
                errors.append(f"missing: {rel}")
                continue
            data = src.read_bytes()
            if PRIVATE.search(data):
                errors.append(f"private path or token found: {rel}")
                continue
            state = "added" if not dst.exists() else (
                "unchanged" if sha(dst.read_bytes()) == sha(data) else "updated")
            report.append(f"{state:9} {sha(data)[:12]} {rel}")
            if state != "unchanged":
                plan.append((dst, data))
            inventory.append({"order": order, "file": rel, "module": name, "sha256": sha(data)})

    print("\n".join(report))
    for name in unreviewed:
        print(f"unreviewed (not copied; add to manifest.json if it is yours): {name}")
    for name in sorted(set(cfg["modules"]) - set(custom)):
        print(f"not enabled (repository copy retained): {name}")
    if errors:
        sys.exit("Stopped, nothing written:\n  " + "\n  ".join(errors))
    if a.dry_run:
        print(f"Dry run: {len(plan)} file(s) would change.")
        return

    commit = a.commit or a.push
    if commit and git("diff", "--cached", "--name-only"):
        sys.exit("Stopped: you already have staged changes. Commit or unstage them first.")
    inv = REPO / "docs/module_inventory.json"
    plan.append((inv, (json.dumps({"load_order": custom, "files": inventory}, indent=2) + "\n").encode()))
    for dst, data in plan:
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(data)
    if not commit:
        print("Files written. Review with: git status && git diff")
        return

    managed = [f"{DEST}/{i['file']}" for i in inventory] + ["docs/module_inventory.json"]
    git("add", "--", *managed)
    if git("diff", "--cached", "--name-only"):
        git("commit", "-m", "Sync active FL27 modules")
        print("Committed", git("rev-parse", "HEAD"))
    else:
        print("Nothing to commit.")
    if a.push:
        if git("branch", "--show-current") != "main":
            sys.exit("Not on main; not pushing.")
        git("push", "origin", "main")
        print("Pushed. Remote main:", git("ls-remote", "origin", "refs/heads/main").split()[0])


if __name__ == "__main__":
    main()

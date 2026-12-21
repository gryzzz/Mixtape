#!/usr/bin/env python3
"""Met à jour le cask Homebrew, le manifeste Scoop et les manifestes winget.

Usage : python3 tools/update_packages.py VERSION FICHIER_DMG FICHIER_EXE [--root DOSSIER]
Appelé par .github/workflows/build.yml après chaque nouvelle version.
"""
import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

VERSION_RE = re.compile(r"^\d+(\.\d+)*$")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def update_cask(path, version, digest):
    text = path.read_text(encoding="utf-8")
    new, n1 = re.subn(r'(?m)^(\s*version )"[^"]*"', rf'\g<1>"{version}"', text, count=1)
    new, n2 = re.subn(r'(?m)^(\s*sha256 )"[0-9a-f]{64}"', rf'\g<1>"{digest}"', new, count=1)
    if n1 != 1 or n2 != 1:
        sys.exit(f"{path}: ligne version ou sha256 introuvable")
    path.write_text(new, encoding="utf-8")


def update_scoop(path, version, digest):
    data = json.loads(path.read_text(encoding="utf-8"))
    data["version"] = version
    data["url"] = data["autoupdate"]["url"].replace("$version", version)
    data["hash"] = digest
    path.write_text(json.dumps(data, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")


def version_key(name):
    return tuple(int(p) for p in name.split("."))


def update_winget(base, version, digest):
    """Copie le dossier de la dernière version vers <version>/ en changeant version et hash."""
    olds = sorted((d for d in base.iterdir() if d.is_dir() and VERSION_RE.match(d.name)),
                  key=lambda d: version_key(d.name))
    if not olds:
        sys.exit(f"{base}: aucun manifeste winget existant à copier")
    src = olds[-1]
    old_version = src.name
    files = {f.name: f.read_text(encoding="utf-8") for f in src.glob("*.yaml")}
    if not files:
        sys.exit(f"{src}: aucun fichier .yaml")
    dst = base / version
    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True, exist_ok=True)
    for name, text in files.items():
        text = text.replace(f"PackageVersion: {old_version}", f"PackageVersion: {version}")
        text = text.replace(f"/v{old_version}/", f"/v{version}/").replace(f"/tag/v{old_version}", f"/tag/v{version}")
        text = re.sub(r"(InstallerSha256: )[0-9A-Fa-f]{64}", rf"\g<1>{digest.upper()}", text)
        (dst / name).write_text(text, encoding="utf-8")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("version")
    ap.add_argument("dmg")
    ap.add_argument("exe")
    ap.add_argument("--root", default=Path(__file__).resolve().parent.parent, type=Path)
    a = ap.parse_args()
    if not VERSION_RE.match(a.version):
        sys.exit(f"Version invalide : {a.version}")
    mac, win = sha256(a.dmg), sha256(a.exe)
    update_cask(a.root / "Casks" / "mixtape.rb", a.version, mac)
    update_scoop(a.root / "bucket" / "mixtape.json", a.version, win)
    update_winget(a.root / "winget" / "manifests" / "g" / "gryzzz" / "Mixtape", a.version, win)
    print(f"v{a.version} — Mac {mac} — Windows {win}")


if __name__ == "__main__":
    main()

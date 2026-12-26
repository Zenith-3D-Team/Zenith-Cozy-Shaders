#!/usr/bin/env python3
"""Writes dist/cozy-shaders_<version>.zip: this add-on with the Cozy model pack as its models/ folder.

    python tools/build_release.py --pack <the folder build_cozy_pack.py wrote, with pack.json> [--out <folder>]

The pack isn't kept in this repository (Zenith's tools/models/stylized/build_cozy_pack.py makes it). The same inputs
give the same zip, byte for byte, on one Python and zlib. Uploads nothing.
"""
import argparse
import hashlib
import json
import pathlib
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
ADDON_FILES = ("LICENSE", "CREDITS.md", "README.md", "addon.json", "main.gd")
ADDON_FOLDERS = ("scripts", "shaders")
LEFT_OUT = (".import", ".tmp", ".blend1", ".pyc")


def files_under(folder):
    for p in sorted(folder.rglob("*"), key=lambda q: q.relative_to(folder).as_posix()):
        rel = p.relative_to(folder)
        if p.is_file() and not any(x.startswith(".") or x == "__pycache__" for x in rel.parts) and p.suffix.lower() not in LEFT_OUT:
            yield p, rel.as_posix()


def build(pack, out):
    manifest = json.loads((ROOT / "addon.json").read_text(encoding="utf-8"))
    if not (pack / "pack.json").is_file():
        sys.exit(f"{pack.name}: no pack.json in it")
    info = json.loads((pack / "pack.json").read_text(encoding="utf-8"))
    if not str(info.get("look", "")).startswith(manifest["id"] + "/"):
        sys.exit(f"{pack.name}/pack.json names no look of {manifest['id']}: its models would be on under every look")
    entries = [(ROOT / n, n) for n in ADDON_FILES]
    for folder in ADDON_FOLDERS:
        entries += [(p, f"{folder}/{rel}") for p, rel in files_under(ROOT / folder)]
    entries += [(p, f"{manifest['model_pack']}/{rel}") for p, rel in files_under(pack)]
    out.mkdir(parents=True, exist_ok=True)
    target = out / f"{manifest['id']}_{manifest['version']}.zip"
    with zipfile.ZipFile(target, "w") as z:
        for p, name in entries:
            entry = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            entry.external_attr = 0o100644 << 16
            entry.create_system = 3
            data = p.read_bytes()
            if p.suffix.lower() in (".gd", ".gdshader", ".json", ".md") or p.name == "LICENSE":
                data = data.replace(b"\r\n", b"\n")  # the same zip from a checkout with either line ending
            z.writestr(entry, data, zipfile.ZIP_DEFLATED, 9)
    return target, len(entries)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--pack", required=True, type=pathlib.Path)
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "dist")
    a = ap.parse_args(argv)
    target, count = build(a.pack.resolve(), a.out)
    data = target.read_bytes()
    print(f"{target.name}: {count} files, {len(data)} bytes, sha256 {hashlib.sha256(data).hexdigest()}")


if __name__ == "__main__":
    main()

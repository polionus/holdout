#!/usr/bin/env python3
"""Unpacks Sketchfab glTF downloads from downloads/ into the game's asset folders.

    python3 tools/unpack_downloads.py

Each zip is matched to a weapon (or the arms) by keywords in its file name,
extracted to assets/weapons/<id>/ (or assets/arms/), and its textures are
scaled down to at most 2048 px. Only model, texture and licence files are
extracted, and paths that would escape the target folder are refused.
Writes assets/weapons/sources.json with each model's title, author and licence
(read from the licence file Sketchfab includes), for CREDITS.md.
"""
import json
import pathlib
import re
import shutil
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOWNLOADS = ROOT / "downloads"
MAX_TEXTURE = 2048
ALLOWED = {".gltf", ".bin", ".png", ".jpg", ".jpeg", ".webp", ".txt"}

# id -> keywords found in the zip name (lower case, any separator).
MATCH = {
    "arms": ["arms"],
    "p9": ["usp"],
    "ranger": ["remington", "870"],
    "hornet": ["mp5"],
    "sentinel": ["ak74", "ak_74", "ak-74"],
    "longbow": ["m14"],
    "reaper": ["m249"],
    "howler": ["desert", "eagle"],
    "thrasher": ["saiga", "komrad"],
    "raptor": ["m40"],
}


def target_for(name: str):
    n = name.lower()
    for key, words in MATCH.items():
        if any(w in n for w in words):
            return key
    return None


def safe_extract(zf: zipfile.ZipFile, dest: pathlib.Path) -> int:
    count = 0
    dest_resolved = dest.resolve()
    for info in zf.infolist():
        if info.is_dir():
            continue
        rel = pathlib.PurePosixPath(info.filename)
        if rel.suffix.lower() not in ALLOWED:
            continue
        out = (dest / rel).resolve()
        if dest_resolved not in out.parents:
            print(f"  refused path {info.filename}")
            continue
        out.parent.mkdir(parents=True, exist_ok=True)
        with zf.open(info) as src, open(out, "wb") as dst:
            shutil.copyfileobj(src, dst)
        count += 1
    return count


def shrink_textures(folder: pathlib.Path) -> None:
    try:
        from PIL import Image
    except ImportError:
        print("  Pillow not installed; textures left at full size")
        return
    Image.MAX_IMAGE_PIXELS = 8192 * 8192
    for f in folder.rglob("*"):
        if f.suffix.lower() not in {".png", ".jpg", ".jpeg"}:
            continue
        with Image.open(f) as im:
            if max(im.size) <= MAX_TEXTURE:
                continue
            scale = MAX_TEXTURE / max(im.size)
            size = (max(1, round(im.width * scale)), max(1, round(im.height * scale)))
            small = im.resize(size, Image.LANCZOS)
            small.save(f, quality=92) if f.suffix.lower() != ".png" else small.save(f, optimize=True)
        print(f"  {f.name}: scaled to {size[0]}x{size[1]}")


def read_licence(folder: pathlib.Path) -> dict:
    """Reads Sketchfab's license.txt ("* title:\tName" lines)."""
    lic = next(folder.rglob("license.txt"), None)
    if lic is None:
        return {}
    info = {}
    for line in lic.read_text(errors="replace").splitlines():
        m = re.match(r"\*\s*(title|source|author|license type):\s*(.+)", line.strip())
        if not m:
            continue
        key, value = m.group(1), m.group(2).strip()
        if key == "author":
            value = re.sub(r"\s*\(https?://[^)]*\)", "", value)
        elif key == "license type":
            key = "license"
            value = re.sub(r"\s*\(.*\)", "", value)
        elif key == "source":
            key = "url"
        info[key] = value
    return info


def main() -> int:
    if not DOWNLOADS.is_dir():
        print(f"No {DOWNLOADS} folder.")
        return 1
    zips = sorted(DOWNLOADS.glob("*.zip"))
    if not zips:
        print("No zip files in downloads/.")
        return 1
    sources_path = ROOT / "assets" / "weapons" / "sources.json"
    sources = json.loads(sources_path.read_text()) if sources_path.exists() else {}
    for z in zips:
        key = target_for(z.name)
        if key is None:
            print(f"? {z.name}: no match, skipped")
            continue
        dest = ROOT / "assets" / ("arms" if key == "arms" else f"weapons/{key}")
        if dest.exists():
            shutil.rmtree(dest)
        dest.mkdir(parents=True)
        with zipfile.ZipFile(z) as zf:
            n = safe_extract(zf, dest)
        print(f"{z.name} -> {dest.relative_to(ROOT)} ({n} files)")
        shrink_textures(dest)
        info = read_licence(dest)
        if info:
            sources[key] = info
            print(f"  {info}")
    sources_path.parent.mkdir(parents=True, exist_ok=True)
    sources_path.write_text(json.dumps(sources, indent=2) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())

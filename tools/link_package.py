#!/usr/bin/env python3
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
build = root / "build"
files = [
    (build / "blaze-storm.gpe", "app.gpe"),
    (build / "game.vm", "game.vm"),
    (build / "scenery.bin", "scenery.bin"),
    (build / "levels.bin", "levels.bin"),
    (build / "nodes.bin", "nodes.bin"),
    (build / "lod.bin", "lod.bin"),
    (build / "assets/fleet.bin", "assets/fleet.bin"),
    (build / "assets/glyphs.bin", "assets/glyphs.bin"),
]
for i, _ in enumerate(json.loads((root / "project.json").read_text())["music"]):
    track = f"assets/track{i}.ogg"
    files.append((build / track, track))
for source, _ in files:
    if not source.is_file():
        raise SystemExit(f"missing build output {source.relative_to(root)}")
dest = root / "dist/link.zip"
dest.parent.mkdir(exist_ok=True)
with ZipFile(dest, "w", compression=ZIP_DEFLATED) as archive:
    for source, name in files:
        archive.write(source, name)
print(dest, dest.stat().st_size, "bytes")

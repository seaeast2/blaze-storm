#!/usr/bin/env python3
import json
import hashlib
import os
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
project = json.loads((root / "project.json").read_text())
player = os.environ.get("BLAZE_PLAYER")
if player:
    files[0] = (Path(player), "app.gpe")
for notice in project.get("licenses", []):
    files.append((root / notice, notice))
for i, _ in enumerate(project["music"]):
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

# The launcher discovers INI files in GAME, one level above each game folder.
menu = root / "caanoo"
sdk = Path(os.environ["STUDIO"]) / "build/sdk/GPH_SDK/tools"
libs = sdk / "gcc-4.2.4-glibc-2.7-eabi/arm-gph-linux-gnueabi/sys-root/usr/lib"
sd = dest.parent / (project["archive"] + ".zip")
folder = "GAME/blaze-storm/"
with ZipFile(sd.with_suffix(".tmp"), "w", compression=ZIP_DEFLATED) as archive:
    ini = (menu / "blaze-storm.ini").read_text().replace("\n", "\r\n")
    archive.writestr("GAME/blaze-storm.ini", ini)
    for name in ("icon.png", "title.png", "Play.gpe"):
        archive.write(menu / name, folder + name)
    for name in ("libglport.so.0", "libopengles_lite.so"):
        archive.write(libs / name, folder + "lib/" + name)
    for source, name in files:
        archive.write(source, folder + ("blaze-storm.gpe" if name == "app.gpe" else name))
sd.with_suffix(".tmp").replace(sd)
digest = hashlib.sha256(sd.read_bytes()).hexdigest()
sd.with_suffix(".zip.sha256").write_text(f"{digest}  {sd.name}\n")
print(sd, sd.stat().st_size, "bytes")

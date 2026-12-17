"""Verify the store assets and package only the handoff files."""
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile

destination = Path(sys.argv[1]).resolve()
os.chdir(Path(__file__).resolve().parent)
locale = Path("en-US")
parts = (locale / "listing.md").read_text().split("\n## ")[1:]
fields = dict(part.strip().split("\n\n", 1) for part in parts)
for name, limit in [("App name", 30), ("Subtitle", 30), ("Promotional text", 170),
                    ("Keywords", 100), ("Description", 4000)]:
    value = fields[name]
    length = len(value.encode()) if name == "Keywords" else len(value)
    print(f"{name} {length}/{limit}")
    if not 0 < length <= limit:
        raise ValueError(name)
keywords = fields["Keywords"].split(",")
if len(set(keywords)) != len(keywords) or any(len(word) < 3 for word in keywords):
    raise ValueError("Check duplicate or short keywords")


def check_png(path, width, height):
    with path.open("rb") as stream:
        header = stream.read(26)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">IIBB", header[16:]) != (width, height, 8, 2):
        raise ValueError(f"Expected opaque 8-bit RGB at {width} × {height} in {path}")


def ffmpeg(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-xerror", "-y", *args], check=True)


icon = Path("../rummikub-score-ios/Assets.xcassets/AppIcon.appiconset/TileScore.png")
check_png(icon, 1024, 1024)
assets = [Path("README.md"), Path("overview.png")]
assets.extend(locale / item for item in ["listing.md", "support.md", "privacy.md", "review-notes.txt"])
for filename, width, height in [("header.png", 3840, 1646), ("search-results.png", 3840, 2560)]:
    file = locale / filename
    check_png(file, width, height)
    assets.append(file)
with tempfile.TemporaryDirectory() as scratch:
    rows = []
    for device, width, height in [("iPhone", 1320, 2868), ("iPhone-Duo", 2007, 2853),
                                  ("iPad", 2064, 2752)]:
        images = sorted((locale / device).glob("*.png"))
        if [file.name[:2] for file in images] != ["01", "02", "03", "04", "05"]:
            raise ValueError(f"Unexpected screenshot order for {device}")
        for file in images:
            check_png(file, width, height)
        assets.extend(images)
        row = Path(scratch) / f"{device}.png"
        ffmpeg("-pattern_type", "glob", "-i", locale / device / "*.png", "-vf",
               "scale=284:-1,tile=5x1:padding=14:margin=14:color=0xFFF7E7", "-frames:v", "1", row)
        rows.append(row)
        print(f"{device} checked {len(images)} images at {width} × {height}")
    inputs = [arg for row in rows for arg in ("-i", row)]
    ffmpeg(*inputs, "-filter_complex", f"vstack=inputs={len(rows)}", "-frames:v", "1", "overview.png")

for movie, width, height in [(locale / "preview.mp4", 886, 1920),
                             (locale / "iPad/preview.mp4", 1200, 1600)]:
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_format", "-show_streams", "-of", "json", movie]))
    video, audio = info["streams"]
    if not (15 <= float(info["format"]["duration"]) <= 30 and movie.stat().st_size < 500_000_000
            and (video["width"], video["height"], video["codec_name"]) == (width, height, "h264")
            and video["level"] <= 40 and video["avg_frame_rate"] == "30/1"
            and video["field_order"] == "progressive" and 10_000_000 <= int(video["bit_rate"]) <= 12_000_000
            and (audio["codec_name"], audio["channels"], audio["sample_rate"]) == ("aac", 2, "48000")):
        raise ValueError(f"Unexpected app preview format in {movie}")
    ffmpeg("-i", movie, "-f", "null", "-")
    assets.append(movie)

with ZipFile(destination, "w", compression=ZIP_DEFLATED) as archive:
    for file in assets:
        archive.write(file)
    archive.write(icon, "TileScore.png")
with ZipFile(destination) as archive:
    if archive.testzip() is not None:
        raise ValueError("Corrupt ZIP")
    print(f"Verified {len(archive.namelist())} files in {destination}")

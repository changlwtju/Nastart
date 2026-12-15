#!/usr/bin/env python3
"""Build a synthetic local transport stream for paused PGS and audio tests."""
import struct
import subprocess
import tempfile
from pathlib import Path


def segment(kind, payload, seconds):
    pts = round(seconds * 90000)
    return b"PG" + struct.pack(">IIBH", pts, pts, kind, len(payload)) + payload


def subtitle(color, x):
    sets = []
    for index, (start, end) in enumerate(((1.25, 3.25), (5.25, 7.25))):
        width, height = 96, 32
        y = 800
        pcs = struct.pack(">HHBHBBBBHBBHH", 1920, 1080, 0x10, 2 * index, 0x80, 0, 0, 1, 1, 0, 0, x, y)
        window = bytes([1, 0]) + struct.pack(">HHHH", x, y, width, height)
        palette = bytes([0, 0, 0, 16, 128, 128, 0, 1, *color, 255])
        rle = bytes([0, 0xC0, width, 1, 0, 0]) * height
        obj = bytes([0, 1, 0, 0xC0]) + (len(rle) + 4).to_bytes(3, "big")
        obj += struct.pack(">HH", width, height) + rle
        clear = struct.pack(">HHBHBBBB", 1920, 1080, 0x10, 2 * index + 1, 0, 0, 0, 0)
        sets.extend(segment(kind, payload, start) for kind, payload in
                    ((0x16, pcs), (0x17, window), (0x14, palette), (0x15, obj), (0x80, b"")))
        sets += [segment(0x16, clear, end), segment(0x80, b"", end)]
    return b"".join(sets)


def main():
    output = Path(__file__).with_name("paused-pgs.m2ts")
    with tempfile.TemporaryDirectory() as tmp:
        eng, zho = Path(tmp, "eng.sup"), Path(tmp, "zho.sup")
        eng.write_bytes(subtitle((210, 146, 16), 400))  # Yellow, left
        zho.write_bytes(subtitle((81, 240, 90), 1200))  # Red, right
        subprocess.run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-f", "lavfi", "-i", "color=black:size=320x180:rate=12:duration=24",
            "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=48000:duration=24",
            "-f", "lavfi", "-i", "sine=frequency=880:sample_rate=48000:duration=24",
            "-itsoffset", "1.25", "-i", str(eng), "-itsoffset", "1.25", "-i", str(zho),
            "-map", "0:v", "-map", "1:a", "-map", "2:a",
            "-map", "3:s", "-map", "4:s", "-c:v", "libx264", "-preset", "ultrafast", "-g", "48",
            "-c:a", "ac3", "-b:a", "32k", "-c:s", "copy", "-metadata:s:a:0", "language=eng",
            "-metadata:s:a:1", "language=zho", "-metadata:s:s:0", "language=eng",
            "-metadata:s:s:1", "language=zho", "-mpegts_m2ts_mode", "1", str(output),
        ], check=True)


if __name__ == "__main__":
    main()

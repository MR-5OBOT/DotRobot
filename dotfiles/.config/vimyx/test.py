# Two buttons with a separator line under them: detect must find the buttons and nothing else.
import subprocess
import os
import tempfile
from pathlib import Path

W, H = 400, 120
picture = bytearray(b"\xff" * W * H * 3)
for x, y, w, h in (40, 50, 20, 20), (300, 50, 20, 20), (0, 90, W, 1):
    for row in range(y, y + h):
        picture[(row * W + x) * 3 : (row * W + x + w) * 3] = bytes(w * 3)
out = subprocess.run(["./detect"], input=b"P6 %d %d 255\n" % (W, H) + picture, capture_output=True, check=True).stdout
found = sorted([int(n) for n in line.split()] for line in out.splitlines())
assert len(found) == 2 and all(abs(a - b) <= 2 for box, want in zip(found, ([40, 50, 20, 20], [300, 50, 20, 20])) for a, b in zip(box, want)), found

# A single control keeps its outline. A group keeps the controls inside it.
width, height = 230, 90
nested = bytearray(b"\xff" * width * height * 3)
for x, y, w, h, filled in [(10, 20, 30, 30, False), (20, 30, 10, 10, True),
                           (70, 20, 58, 32, False), (80, 30, 10, 10, True),
                           (109, 30, 10, 10, True)]:
    for row in range(y, y + h):
        for col in range(x, x + w):
            if filled or row in (y, y + h - 1) or col in (x, x + w - 1):
                offset = (row * width + col) * 3
                nested[offset : offset + 3] = b"\0\0\0"
out = subprocess.check_output(["./detect"], input=b"P6 %d %d 255\n" % (width, height) + nested)
assert sorted(out.splitlines()) == [b"108 29 12 12", b"79 29 12 12", b"9 19 32 32"], out

with tempfile.TemporaryDirectory() as directory:
    qs = Path(directory) / "qs"
    qs.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
    qs.chmod(0o755)
    env = dict(os.environ, PATH=directory + os.pathsep + os.environ["PATH"])
    for args, event in (([], "open"), (["open"], "open"), (["close"], "close")):
        result = subprocess.run(["./vimyx", *args], env=env, text=True, capture_output=True, check=True)
        assert result.stdout.splitlines() == ["ipc", "call", "vimyx", event]
    assert subprocess.run(["./vimyx", "--help"], env=env, capture_output=True).returncode == 0
    assert subprocess.run(["./vimyx", "bad"], env=env, capture_output=True).returncode == 2

for args, data in ((["0"], b""), (["nan"], b""), ([], b"P6 400 120 15\n" + picture),
                   ([], b"P6 400 120 255\n" + picture[:20])):
    assert subprocess.run(["./detect", *args], input=data, capture_output=True).returncode == 1

import struct
import sys
import zlib
import numpy as np

n = 256
rng = np.random.default_rng(7)
f = np.fft.fftfreq(n) * n
r = np.hypot(*np.meshgrid(f, f))
s = np.fft.fft2(rng.normal(size=(n, n))) * np.where((r >= 3) & (r < 48), 1 / np.maximum(r, 1) ** 1.5, 0)
a = np.real(np.fft.ifft2(s))
b = (np.clip(a / a.std() * .16 + .5, 0, 1) * 255).astype("uint8")


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


raw = b"".join(b"\0" + row.tobytes() for row in b)
with open(sys.argv[1], "wb") as out:
    out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 0, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

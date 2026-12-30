import os
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1]
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
CONTRAST = {"wood": .95, "bark": 1.0, "stone": .95, "thatch": .85, "leaf": .92, "blossom": .85, "needle": .9, "fur": 1.5, "feather": 1.35, "wool": 1.25}
HUE = {"wood": .45, "bark": .5, "stone": .7, "thatch": .7, "leaf": .8, "blossom": .9, "needle": .8, "fur": .8, "feather": .7, "wool": .8}


def seamless(a, m):
    for axis in (0, 1):
        a = np.moveaxis(a, axis, 0)
        n = a.shape[0]
        t = np.linspace(0, 1, m)[:, None, None]
        t = t * t * (3 - 2 * t)
        a = np.moveaxis(np.concatenate([a[:m] * t + a[n - m:] * (1 - t), a[m:n - m]]), 0, axis)
    return a


for name in CONTRAST if __name__ == "__main__" else []:
    a = np.asarray(Image.open(os.path.join(HERE, "textures", name + ".png")).convert("RGB"), float)
    broad = np.asarray(Image.fromarray(np.uint8(a)).filter(ImageFilter.GaussianBlur(130)), float)
    a = seamless(a - (broad - broad.mean((0, 1))) * .8, 90)
    ratio = a / a.mean((0, 1))
    grey = (ratio * np.array([.299, .587, .114])).sum(2, keepdims=True)
    ratio = grey + (ratio - grey) * HUE[name]
    ratio = 1 + (ratio - 1) * CONTRAST[name]
    ratio = np.where(ratio > 1.3, 1.3 + (ratio - 1.3) * .5, ratio)
    page = Image.fromarray(np.uint8(np.clip(ratio * 128, 0, 255))).resize((512, 512), Image.LANCZOS)
    page.save(os.path.join(OUT, name + ".png"))
    q = np.asarray(page, float)
    print(name, q.mean((0, 1)).round(), "contrast", q.mean(2).std().round(1), "seam", np.abs(q[0] - q[-1]).mean().round(1), np.abs(q[:, 0] - q[:, -1]).mean().round(1), "inner", np.abs(q[200] - q[201]).mean().round(1))

if __name__ == "__main__":
    LAYERS = ["wood", "stone", "thatch", "bark", "leaf", "blossom", "needle"]
    strip = Image.new("RGB", (512, 512 * 8), (128, 128, 128))
    for i, name in enumerate(LAYERS):
        strip.paste(Image.open(os.path.join(OUT, name + ".png")), (0, 512 * i))
    strip.save(os.path.join(OUT, "paint_tiles.png"))

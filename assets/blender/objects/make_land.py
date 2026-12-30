import os
import sys

import numpy as np
from PIL import Image, ImageFilter

from make_textures import seamless

HERE = os.path.dirname(os.path.abspath(__file__))
LOOK = {"grass": (.95, .8), "cliff": (.80, .30), "sand": (.9, .7), "water": (.8, .8)}
strip = Image.new("RGB", (512, 2048))
for i, (name, (force, hue)) in enumerate(LOOK.items()):
    a = np.asarray(Image.open(os.path.join(HERE, "textures", name + ".png")).convert("RGB"), float)
    broad = np.asarray(Image.fromarray(np.uint8(a)).filter(ImageFilter.GaussianBlur(130)), float)
    a = seamless(a - (broad - broad.mean((0, 1))) * .85, 110)
    ratio = a / a.mean((0, 1))
    grey = (ratio * np.array([.299, .587, .114])).sum(2, keepdims=True)
    ratio = 1 + (grey + (ratio - grey) * hue - 1) * force
    ratio = np.where(ratio > 1.3, 1.3 + (ratio - 1.3) * .5, ratio)
    if name == "cliff":
        ratio = np.where(ratio < .8, .8 - (.8 - ratio) * .45, ratio)
    page = Image.fromarray(np.uint8(np.clip(ratio * 128, 0, 255))).resize((512, 512), Image.LANCZOS)
    q = np.asarray(page, float)
    print(name, q.mean((0, 1)).round(), "contrast", q.mean(2).std().round(1), "seam", np.abs(q[0] - q[-1]).mean().round(1), np.abs(q[:, 0] - q[:, -1]).mean().round(1), "inner", np.abs(q[200] - q[201]).mean().round(1))
    strip.paste(page, (0, 512 * i))
strip.save(sys.argv[2])

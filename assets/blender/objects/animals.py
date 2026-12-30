import json
import os
import sys
import types

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
SAMPLE = os.path.abspath(os.path.join(HERE, "..", "..", "..", "build", "objects", "sample"))
SOURCE = os.path.join(HERE, "..", "creatures", "build_creatures.py")

text = open(SOURCE, encoding="utf-8").read()


def swap(a, b):
    global text
    assert a in text, a
    text = text.replace(a, b, 1)


swap("    c.eyes(.078, .575, .765", "    QUILLS.braid(c, (0, .16, .60), -.42, BODY, 0.0)\n    c.eyes(.078, .575, .765")
swap("((0, -.188, .100), .004)], deep,", "((0, -.188, .100), .004)], mix(deep, moss, .65),")
swap("{HEAD: .05}, size=256)", "{HEAD: .05}, size=512)")
swap('"flap": 1.15}, size=128)', '"flap": 1.15}, size=256)')
text = text.replace("        color *= (1 + flow * .035)[:, None]\n", "        color = STROKES(self.name, at, facing, color, owner, kinds_at)\n", 1)
text = text.replace("        skin = np.flatnonzero(owner < 0)\n", "        skin = np.flatnonzero(owner < 0)\n        kinds_at = np.full(len(at), -1)\n        for i in np.flatnonzero(owner >= 0):\n            kinds_at[i] = 100 + self.extra[owner[i]][3]\n", 1)
text = text.replace("            one, two, gap = self.parts_near(at[skin])\n", "            one, two, gap = self.parts_near(at[skin])\n            kinds_at[skin] = one\n", 1)
text = text.replace("np.array([.62, .50, .52])", "np.array([.82, .68, .60])", 1)
assert text.count("kinds_at") >= 4 and "STROKES" in text
bc = types.ModuleType("bc")
bc.__file__ = SOURCE
import quills
bc.QUILLS = quills
exec(compile(text, SOURCE, "exec"), bc.__dict__)
bc.OUT = SAMPLE
from_bc = ("BODY", "HEAD", "FL", "FR", "BL", "BR", "TAIL", "WL", "WR", "EAR", "EYE", "GLOW", "BEAD", "Creature", "lin", "mix", "step", "quad_legs", "math")
globals().update({k: getattr(bc, k) for k in from_bc})
LEGS = (FL, FR, BL, BR)


def sheet(name):
    image = bpy.data.images.load(os.path.join(SAMPLE, name + ".png"))
    wide, tall = image.size
    page = np.array(image.pixels[:], dtype=np.float32).reshape(tall, wide, 4)[::-1, :, :3] * 2
    return page


def look(page, u, v):
    tall, wide, _ = page.shape
    x, y = (u % 1) * wide, (v % 1) * tall
    i, j = x.astype(int), y.astype(int)
    a, b = (x - i)[:, None], (y - j)[:, None]
    q = lambda s, t: page[t % tall, s % wide]
    return (q(i, j) * (1 - a) + q(i + 1, j) * a) * (1 - b) + (q(i, j + 1) * (1 - a) + q(i + 1, j + 1) * a) * b


def wrap(page, p, n, k, slant):
    p = p + np.stack([np.sin(p[:, 1] * k * 7.0 + p[:, 2] * k * 4.0), np.sin(p[:, 2] * k * 6.0 + p[:, 0] * k * 5.0), np.sin(p[:, 0] * k * 6.5 + p[:, 1] * k * 3.7)], 1) * .018 / k
    w = np.abs(n) ** 5
    w /= w.sum(1, keepdims=True)
    c, s = np.cos(slant), np.sin(slant)
    side_u, side_v = p[:, 1] * c - p[:, 2] * s, -p[:, 1] * s - p[:, 2] * c
    return look(page, side_u * k, side_v * k) * w[:, :1] + look(page, (p[:, 0] + .37) * k, -p[:, 2] * k) * w[:, 1:2] + look(page, (p[:, 0] + .61) * k, -p[:, 1] * k) * w[:, 2:]


PAGES = {}
LOOKS = {"sheep": ("wool", 1.9, 0.0, .80, "fur", 3.0), "deer": ("fur", .95, .95, 1.25, "fur", 1.5), "fox": ("fur", 1.0, .95, .75, "fur", 1.9), "bear": ("fur", .62, .8, .75, "fur", 1.0),
         "penguin": ("fur", 1.7, 0.0, .55, "fur", 2.4), "crane": ("fur", 1.5, .9, .55, "fur", 1.9), "crane_fly": ("fur", 1.4, 1.2, .55, "fur", 1.4), "owl": ("fur", 2.2, 0.0, .70, "fur", 2.8),
         "owl_fly": ("fur", 2.2, 1.2, .70, "fur", 2.6), "bird": ("fur", 3.2, 1.2, .55, "fur", 3.4), "beetle": ("stone", 1.5, 0.0, .55, "stone", 2.2), "butterfly": ("stone", 2.0, 0.0, .35, "stone", 3.0),
         "frog": ("stone", 2.0, 0.0, .42, "stone", 2.6), "tadpole": ("stone", 2.6, 0.0, .32, "stone", 3.0)}


def strokes(name, at, facing, color, owner, kinds):
    kind, k, slant, force, other, k2 = LOOKS[name]
    for n in (kind, other):
        if n not in PAGES:
            PAGES[n] = sheet(n)
    pattern = wrap(PAGES[kind], at, facing, k, slant)
    limbs = np.isin(kinds, [*LEGS, 13, 14, HEAD, 100 + EAR])
    if limbs.any():
        fine = wrap(PAGES[other], at[limbs], facing[limbs], k2, 0.0 if name in ("sheep", "owl", "penguin") else .35)
        if name == "sheep":
            woolly = (kinds[limbs] == HEAD) & (color[limbs][:, 2] > .52)
            pattern[limbs] = np.where(woolly[:, None], pattern[limbs], 1 + (fine - 1) * np.where((kinds[limbs] == HEAD)[:, None], .30, 1.1))
        else:
            pattern[limbs] = fine
    glow = np.isin(kinds, [100 + GLOW, 100 + BEAD])
    if name in ('fox', 'crane', 'crane_fly', 'bird', 'bear', 'sheep'):
        grey = pattern.mean(1, keepdims=True)
        pattern = grey + (pattern - grey) * ({'fox': .15, 'sheep': .65}.get(name, .5))
    pattern = 1 + (pattern - 1) * force * (.30 if name == "sheep" else .36)
    if name in FLYERS:
        made = kinds >= 100
        pattern[made] = 1 + (pattern[made] - 1) * .30
        cell, chance, force, lying = FLYERS[name]
        if chance:
            u = at[:, 0] if lying else np.arctan2(at[:, 0], at[:, 1]) * np.maximum(np.hypot(at[:, 0], at[:, 1]).mean(), .02)
            v = at[:, 1] if lying else at[:, 2]
            line = quills.marks(at, u, v, cell, chance, 3.0) * (~made) * (kinds != HEAD) * force
            pattern = pattern * (1 - line[:, None] * np.array([.38, .52, .66]))
    if name == "butterfly":
        reach, turn = np.hypot(at[:, 0], at[:, 1]), np.arctan2(at[:, 1], np.abs(at[:, 0]))
        vein = np.zeros(len(at))
        for a in (1.02, .78, .52, .28, -.10, -.38, -.68, -1.02):
            vein = np.maximum(vein, np.clip(1.35 - np.abs(turn - a - .10 * np.sin(reach * 40)) * reach / .0008, 0, 1))
        wings = np.isin(kinds, [100 + bc.WL, 100 + bc.WR])
        pattern = pattern * (1 - (vein * np.clip((reach - .018) * 60, 0, 1) * wings)[:, None] * np.array([.24, .24, .16]))
    pattern[glow] = 1 + (pattern[glow] - 1) * .35
    shown = np.where(color <= .0031308, color * 12.92, 1.055 * np.maximum(color, 1e-6) ** (1 / 2.4) - .055)
    shown = np.clip(shown * np.clip(pattern, .35, 1.6), 0, 1)
    return np.where(shown <= .04045, shown / 12.92, ((shown + .055) / 1.055) ** 2.4)


FLYERS = {"penguin": (.046, 0, 0, False), "crane": (.050, 0, 0, False), "crane_fly": (.055, 0, 0, True), "owl": (.050, 0, 0, False), "owl_fly": (.046, 0, 0, True), "bird": (.030, 0, 0, True)}
bc.STROKES = strokes
RECOLOR = {
    "sheep": {"#FFF5E3": "#FFF1D6", "#E6D9C6": "#E2CBA8", "#F6DCC2": "#F6D2AC", "#A98C78": "#A3826A", "#84695A": "#64452F", "#F0B8A4": "#EE9A7C", "#EBC7AE": "#EFB899", "#E3AE58": "#D49022"},
    "deer": {"#E8BE8E": "#D8A878", "#CFA070": "#A97C58", "#F6E7CC": "#FBE6C2", "#8A6A56": "#5F3E2B", "#FBEFD6": "#FFEFCB", "#DCB084": "#CB986C", "#FFE6A0": "#EFCF8A", "#9EDBCB": "#6DB3A8", "#5C463B": "#4A3226"},
    "fox": {"#F1F5FF": "#FBF3E8", "#E2EAF6": "#96AECC", "#A3ADBC": "#75828F", "#CDF2F7": "#76B8CB", "#5A6475": "#46526A"},
    "bear": {"#FFF3DC": "#FCE9CB", "#EBDDC8": "#DBC096", "#CFC3C4": "#B99A86", "#D9BFB4": "#E29B7B", "#6B5A50": "#54392C"},
    "penguin": {"#8295A8": "#5F768E", "#A0B2C2": "#8DA4B8", "#FFF1D8": "#FFEBC8", "#EDB48A": "#E3A070", "#F3BFAA": "#F09E86", "#E79A62": "#DB8C54"},
    "crane": {"#FCF8EE": "#FFF6E4", "#EADFCF": "#D8B68C", "#A8BED6": "#7896B6", "#F9DFA6": "#DAAF54", "#9A8274": "#866A5A", "#E8A088": "#D98A6C"},
    "bird": {"#FCF8EE": "#E8CFB0", "#E3D8CC": "#9F7D56", "#EBCB92": "#AD6818", "#E7A078": "#D66C36"},
    "butterfly": {"#FBE3A6": "#FBD270", "#A5DAE0": "#8FD0D6", "#C3AEDD": "#B99ADB", "#F1E0C4": "#DCB580", "#C9A98A": "#A87B52"},
    "owl": {"#E4CAAA": "#CDA97E", "#C8AA8C": "#9C7756", "#FAEBCF": "#FFE9C2", "#F9ECDA": "#FFEFD4", "#F0DCB8": "#EFCB8E", "#D8BA98": "#BC946C", "#B4967A": "#8E6242", "#EDBB84": "#DFA35C", "#E9D2AE": "#F0CF98", "#F1DFC2": "#F2D3A2", "#D0B090": "#B8875A", "#E0C4A2": "#C6A078", "#B99C80": "#966A48", "#EFDCBB": "#F5D8A0"},
    "beetle": {"#D0E6A0": "#BACB84", "#B2CF90": "#8FA866", "#88AE8A": "#5E7E58", "#C9B195": "#C29A6A", "#9C806A": "#927660", "#FFDF9A": "#F0B948", "#C6DE96": "#B0C47C", "#A3AE78": "#8B965C"},
}

def recolored(name):
    table = RECOLOR.get(name.split("_")[0], {})
    plain = bc.lin
    bc.lin = lambda h: plain(table.get(h, h))
    try:
        {"crane": lambda: bc.crane(False), "crane_fly": lambda: bc.crane(True)}.get(name, getattr(bc, name.split("_")[0] if name.startswith("crane") else name))()
    finally:
        bc.lin = plain


ALL = ["sheep", "deer", "fox", "bear", "penguin", "crane", "crane_fly", "owl", "owl_fly", "beetle", "bird", "butterfly", "frog", "tadpole"]
wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL
bpy.ops.wm.read_factory_settings(use_empty=True)
path = os.path.join(SAMPLE, "creatures.json")
book = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}
for name in wanted:
    recolored(name)
    book[name] = bc.book[name]
with open(path, "w", encoding="utf-8", newline="\n") as fh:
    json.dump(book, fh)

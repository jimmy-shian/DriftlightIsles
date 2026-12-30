import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.argv = sys.argv[:1] + ["--", "D"]
bpy.ops.wm.read_factory_settings(use_empty=True)
import plants
import spots

OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "game", "assets", "models", "flora"))


def main():
    os.makedirs(OUT, exist_ok=True)
    book = {"plants": {}}
    for name, make in plants.BUILD.items():
        tris, tall, wide = make().ship(OUT)
        book["plants"][name] = {"tris": tris, "height": round(tall, 3), "radius": round(wide, 3)}
        print("FLORA", name, tris, round(tall, 2), round(wide, 2))
    rows, book["shore"] = spots.scatter(plants.BUILD)
    for name in plants.BUILD:
        book["plants"][name]["spots"] = rows[name]
        print("SPOTS", name, len(rows[name]))
    print("SHORE", len(book["shore"]))
    with open(os.path.join(OUT, "flora.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(book, fh, separators=(",", ":"))


main()

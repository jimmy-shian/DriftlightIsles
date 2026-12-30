import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
sys.argv = sys.argv[:1] + ["--", "D"]
bpy.ops.wm.read_factory_settings(use_empty=True)
import place
import trees

OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "game", "assets", "models", "grove"))
BOOK = os.path.join(OUT, "grove.json")
os.makedirs(OUT, exist_ok=True)
kinds = json.load(open(BOOK, encoding="utf-8"))["kinds"] if "spots" in ONLY else trees.ship_all(OUT)
isles = place.run()
with open(BOOK, "w", encoding="utf-8", newline="\n") as fh:
    json.dump({"kinds": kinds, "isles": isles}, fh, separators=(",", ":"))

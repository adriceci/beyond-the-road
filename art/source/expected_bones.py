"""Posición calculada de cada hueso, en ejes de Godot, para contrastarla con lo importado."""
import json
import pathlib
import sys

from mathutils import Matrix

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import clips  # noqa: E402

out = {}
for clip in clips.CHARACTER:
    inverse = (clip.root or Matrix()).inverted()
    rows = []
    for k in range(9):
        time = round(clip.frames * k / 8) / clips.FPS
        bones = {}
        for bone, matrix in clip.at(time)[0].items():
            if bone != "Root":
                p = (inverse @ matrix).translation
                bones[bone] = (p.x, p.z, -p.y)
        rows.append((time, bones))
    out[clip.name] = rows
with open(sys.argv[-1], "w") as file:
    json.dump(out, file)

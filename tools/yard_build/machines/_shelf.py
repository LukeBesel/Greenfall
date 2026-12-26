"""Read just the upper assembly from the original, pre-kit workbench.

Never write to the original file. The near lamp and pilot in particular
are independent materials which switch when the yard loses power.
"""
import json
import struct
from pathlib import Path

import numpy as np

from machines._refits import _remove_castings

SOURCE = Path(__file__).resolve().parents[3] / "assets" / "yard" / "workbench.glb"
# Backboard tools, two uprights, rear monitor ribs. Reuse complete Low
# castings here instead of stripping off the five paint pots or joints.
REPLACED = [
    ((-.420, 1.110, -.420), (.969, 1.680, -.260)),
    ((-1.110, .940, -.450), (-.990, 1.880, -.330)),
    ((.990, .940, -.450), (1.110, 1.880, -.330)),
    ((.418, 1.920, -.361), (.680, 2.065, -.331)),
]


def upper(lod):
    data = SOURCE.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    buf = memoryview(data)[28 + length:]

    def stream(idx):
        a = doc["accessors"][idx]
        view = doc["bufferViews"][a["bufferView"]]
        width = {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[a["type"]]
        dtype = np.dtype({5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}[a["componentType"]])
        if "sparse" in a or view["buffer"] != 0 or "byteStride" in view:
            raise ValueError("workbench.glb streams changed")
        off = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(buf, dtype, count=a["count"] * width, offset=off).reshape(-1, width)

    def read(name):
        node = next(n for n in doc["nodes"] if n["name"] == name)
        if any(x in node for x in ("rotation", "scale", "matrix", "translation")):
            raise ValueError("workbench.glb upper pivot changed")
        result = {}
        for part in doc["meshes"][node["mesh"]]["primitives"]:
            a = part["attributes"]
            mat = doc["materials"][part["material"]]["name"]
            c = stream(a["COLOR_0"])
            # The Low export stores floats, the other grades normalized bytes.
            if c.dtype.kind == "f":
                c = np.rint(np.clip(c, 0, 1) * 255).astype(np.uint8)
            result[mat] = (stream(a["POSITION"]), stream(a["NORMAL"]), stream(a["TEXCOORD_0"]),
                           c, stream(part["indices"]).reshape(-1, 3))
        return result

    base = read(("Upper", "UpperLow", "UpperFar")[lod])
    if lod == 0:
        high = _remove_castings(base["Yard"], REPLACED, 1732)
        low = _remove_castings(read("UpperLow")["Yard"], REPLACED, 536, extract=True)
        arrays = [np.concatenate((a, b)) for a, b in zip(high[:4], low[:4])]
        indices = np.concatenate((high[4], low[4] + len(high[0])))
        base["Yard"] = (*arrays, indices)
    return base

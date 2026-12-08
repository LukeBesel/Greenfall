# Gives every mesh primitive of a .glb one plain placeholder material.
#   python3 art/models/junk/glb_material.py art/models/junk/junk_kit.glb [more.glb ...]
# The junk kits are exported with geometry and UVs only (the game builds their material from the
# three baked maps, planet/junk_looks.gd). A primitive with no material is drawn default white by
# Godot if anything ever shows the mesh as imported, and tools/art_guard.sh fails on it. This adds a
# dull dirt-coloured material to the file so that can not happen. build_junk.py runs it after export.
import json
import struct
import sys


def patch(path, name="junk_kit_placeholder"):
	data = open(path, "rb").read()
	magic, version, _total = struct.unpack_from("<4sII", data, 0)
	assert magic == b"glTF" and version == 2, path + " is not a glTF 2 binary"
	jlen, jtype = struct.unpack_from("<I4s", data, 12)
	assert jtype == b"JSON"
	doc = json.loads(data[20:20 + jlen].decode("utf-8"))
	rest = data[20 + jlen:]
	mats = doc.setdefault("materials", [])
	idx = next((i for i, m in enumerate(mats) if m.get("name") == name), -1)
	if idx < 0:
		mats.append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [0.2, 0.18, 0.15, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.85}})
		idx = len(mats) - 1
	n = 0
	for mesh in doc.get("meshes", []):
		for prim in mesh.get("primitives", []):
			if "material" not in prim:
				prim["material"] = idx
				n += 1
	js = json.dumps(doc, separators=(",", ":")).encode("utf-8")
	js += b" " * ((4 - len(js) % 4) % 4)
	out = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + len(rest)) + struct.pack("<I4s", len(js), b"JSON") + js + rest
	open(path, "wb").write(out)
	return n


if __name__ == "__main__":
	for p in sys.argv[1:]:
		print("[glb] %s: %d primitives given the placeholder material" % (p, patch(p)))

#!/usr/bin/env python3
"""O112 simulated case folding for dynamic asset ids.

For every templated loader (a res:// pattern with %s / concatenated id), collect the ids that exist
on disk with exact case, then scan every string literal in game .gd / data .json for a token that
equals an id only after case folding. Such a token loads on a case-insensitive file system (macOS,
Windows editor) and fails on Linux and in an exported .pck. Also reports ids whose case folding
collides inside one pool. Usage: python3 -I tools/opus/o112/casefold_ids.py [repo_root]
"""
import os, re, subprocess, sys, json
root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
tracked = [t for t in subprocess.run(["git", "-C", root, "ls-files", "-z"], capture_output=True, check=True).stdout.decode().split("\0") if t]

# (pool name, regex over tracked paths capturing the id) -- one per dynamic loader template found
POOLS = {
    "AssetLib.MODEL_DIR": r"art/vendor/polyhaven/models/([^/]+)/\1_1k\.gltf",
    "AssetLib.TEX_DIR": r"art/vendor/polyhaven/textures/([^/]+)/\1_([^/]+)_1k\.jpg",
    "KitMaterials.decal": r"art/kit/decals/([^/]+)\.png",
    "FaunaModels.PARTS": r"art/models/fauna/([^/]+)_parts\.glb",
    "FaunaRig.DIR": r"art/models/fauna/([^/]+)\.glb",
    "JunkLooks.KIT_DIR": r"art/models/junk/([^/]+)\.glb",
    "BaseCharacter.builder": r"planet/sites/character/([^/]+)\.gd",
    "SkyDirector.globe_skies": r"data/globe_skies/([^/]+)\.json",
    "planet env.gd": r"planet/planets/([^/]+)/env\.gd",
    "ItemPicture.DIR": r"ui/pictures/([^/]+)\.png",
    "OutpostPad.DIR": r"art/models/outpost/([^/]+)\.png",
}
pools = {}
for name, rx in POOLS.items():
    r = re.compile(rx)
    ids = set()
    for t in tracked:
        m = r.fullmatch(t)
        if m:
            ids.add(m.group(1))
    pools[name] = ids

def src_files():
    for t in tracked:
        if t.startswith(("addons/", "tests/", "tools/", "website/", "docs/", "screenshots/", "art/vendor/")):
            continue
        if t.endswith((".gd", ".json", ".tscn", ".tres")):
            yield t
STR = re.compile(r'"((?:[^"\\]|\\.)*)"|\'((?:[^\'\\]|\\.)*)\'')
tokens = {}
for t in src_files():
    for i, line in enumerate(open(os.path.join(root, t), encoding="utf-8", errors="replace"), 1):
        for m in STR.finditer(line):
            s = m.group(1) if m.group(1) is not None else m.group(2)
            if 1 < len(s) < 64 and re.fullmatch(r"[A-Za-z0-9_\-]+", s):
                tokens.setdefault(s, []).append(f"{t}:{i}")

report = {"pools": {k: len(v) for k, v in pools.items()}, "tokens": len(tokens), "fold_only": [], "pool_collisions": []}
for name, ids in pools.items():
    folded = {}
    for i in ids:
        folded.setdefault(i.lower(), []).append(i)
    for k, v in folded.items():
        if len(v) > 1:
            report["pool_collisions"].append({"pool": name, "ids": v})
    for tok, where in tokens.items():
        if tok in ids:
            continue
        hit = folded.get(tok.lower())
        # display text ("Rime", "LOCKER") is not an id: only id-shaped tokens (with _ / digit) or
        # tokens that fold onto a mixed-case id (Barrel_01) can be a path that loads on a folding FS only
        id_shaped = bool(re.search(r"[_0-9]", tok)) or any(h != h.lower() for h in (hit or []))
        if hit and id_shaped:
            report["fold_only"].append({"pool": name, "token": tok, "actual": hit, "where": where[:6]})
print(json.dumps(report, indent=1))
sys.exit(1 if report["fold_only"] or report["pool_collisions"] else 0)

#!/usr/bin/env python3
"""Builds a yard machine's GLB from its script in tools/yard_build/machines/.

    python3 tools/yard_build/build.py locker            # writes assets/yard/locker.glb
    python3 tools/yard_build/build.py --all

A machine script defines NAME (the file name) and build(k), which adds parts to the Kit `k`.
build() runs once per detail level; the nodes are named Part, PartLow and PartFar.
"""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "yard"))


def build(name: str, out_dir: str = OUT) -> None:
    mod = importlib.import_module("machines." + name)
    nodes = []
    for lod, suffix in ((0, ""), (1, "Low"), (2, "Far")):
        k = kit.Kit(lod, seed=getattr(mod, "SEED", 7))
        mod.build(k)
        for part, surfs in k.bake().items():
            nodes.append((part + suffix, surfs))
    path = os.path.join(out_dir, getattr(mod, "NAME", name) + ".glb")
    counts = kit.write_glb(path, nodes)
    print(path)
    parts = sorted({n for n in counts if not n.endswith(("Low", "Far"))})
    for p in parts:
        print("  %-22s near %6d   Low %6d   Far %5d" % (p, counts.get(p, 0), counts.get(p + "Low", 0), counts.get(p + "Far", 0)))
    print("  %-22s near %6d   Low %6d   Far %5d" % ("(all parts)", sum(counts.get(p, 0) for p in parts),
        sum(counts.get(p + "Low", 0) for p in parts), sum(counts.get(p + "Far", 0) for p in parts)))


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["--all"]:
        args = sorted(f[:-3] for f in os.listdir(os.path.join(HERE, "machines")) if f.endswith(".py") and not f.startswith("_"))
    for a in args:
        build(a)

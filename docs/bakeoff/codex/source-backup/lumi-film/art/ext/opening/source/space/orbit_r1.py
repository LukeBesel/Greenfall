"""Loads round 1's orbit toolkit (source/orbit/orbit_scene.py: the planet, the haze shell, the re-materialled ark, lamps,
camera helpers) without running one of its shots: executes that file up to its "shots" section in this module's
namespace. Use: `import orbit_r1 as O` after setting O_ARGS in the environment-free way below.

    import orbit_r1; O = orbit_r1.load(w=960, spp=16, tex=None, seg=256, transparent=True)
    O.build_planet(...), O.build_ark(...), O.sun_lamp(...), O.make_camera(...), O.look(...), O.cone(...), O.sc
"""
import os, sys, types
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "../orbit/orbit_scene.py")


def load(w=960, spp=16, tex=None, seg=256, threads=1, shot="none"):
	src = open(SRC).read()
	src = src[:src.index("# ------------------------------------------------------------------ shots")]
	mod = types.ModuleType("orbit_scene_r1"); mod.__file__ = os.path.abspath(SRC)
	argv = sys.argv
	sys.argv = [SRC, shot, "/tmp/unused.png", "--w", str(w), "--spp", str(spp), "--seg", str(seg), "--threads", str(threads)] + (["--tex", tex] if tex else [])
	try:
		exec(compile(src, SRC, "exec"), mod.__dict__)
	finally:
		sys.argv = argv
	return mod

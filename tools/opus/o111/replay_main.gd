extends SceneTree
## [O111] Deterministic replay of the real game in a fresh process, with semantic snapshots.
##
## Boots res://scenes/boot.tscn exactly as the game does (DevHooks reads the same user args), pins the
## global random stream, and adds ReplayProbe (replay_probe.gd) which, every --o111-every frames,
## gathers the "persist" group into GameState (what a save does), takes GameState.to_dict() plus the
## live state of Lumi, robots, fauna and junk cubes, flattens it to path -> value text and writes one
## line per snapshot. Two runs with the same args are then compared by tools/opus/o111/diverge.py.
##
##   godot --headless --fixed-fps 60 --path . -s res://tools/opus/o111/replay_main.gd -- \
##     --fresh --orbit --autoplay --seed=7 --o111-seed=7 --o111-frames=3600 --o111-every=60 --o111-out=/tmp/a.jsonl
## Extra: --o111-full-from=F --o111-full-to=G  snapshot every frame in [F, G] (bisect window)
##        --o111-pin-rngs  O111 proposal: reseed every RandomNumberGenerator that _ready() randomized
##                          (fixture of the proposed production fix; see docs/opus/O111.md)



func _initialize() -> void:
	var Probe: GDScript = load("res://tools/opus/o111/replay_probe.gd")
	var s: int = int(Probe.arg("seed", "111"))
	seed(s)  # the global stream: randf()/randi() everywhere
	var p: Node = Probe.new()
	p.name = "O111Probe"
	root.add_child.call_deferred(p)
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")

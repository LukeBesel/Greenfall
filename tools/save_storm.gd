class_name SaveStorm
extends RefCounted
## [g4] Saving must not change what the running game knows. The far Bot Bay fault was a save
## that dropped a key from the live state (SliceOrbit.persist_save rebuilt GameState.orbit from a
## list that missed "bot_bays"): bought, then gone at the next autosave. This hunts that whole
## class while a game is played: every S game seconds (default 20) it lists every key path of the
## live state (GameState.to_dict(), dictionaries of up to 96 keys, 5 deep), saves the game the way
## the autosave does, and lists them again in the same frame. A path that was there before the
## save and is gone after it is state the save threw away: `[save-storm] LOST path` (once per
## path), and the run exits 1 with --save-storm-quit when the game ends by --quit-after.
## Use with the autoplay: `-- --fresh --orbit --autoplay --time-scale=8 --save-storm --quit-after=N`
## (add `--orbit-hop=K --hop-skip --rocket` to play at a far base; it needs `--save-dir=NAME`, since
## a --fresh run saves nowhere else). `--save-storm-fault` plants a key no save keeps: it must be
## reported LOST. `[save-storm]` lines, then PASS / FAIL.

const TAG: String = "[save-storm]"

static var _lost: Dictionary = {}
static var _saves: int = 0
static var _paths_max: int = 0
static var _active: bool = false


static func run_dev(so: SliceOrbit) -> void:
	if _active:
		return
	_active = true
	var tree: SceneTree = so.w.get_tree()
	var every: float = DevHooks.get_f("save-storm", 20.0)
	if every < 1.0:
		every = 20.0
	print("%s on: a save every %.0f game s, key paths compared before and after" % [TAG, every])
	tree.root.tree_exiting.connect(report)
	while true:
		await tree.create_timer(every, false).timeout
		if not is_instance_valid(so) or not so.is_inside_tree():
			await tree.process_frame
			var cs: Node = tree.current_scene
			if cs == null or not ("orbit" in GameState):
				continue
		if DevHooks.has("save-storm-fault") and _saves == 0:  # proves the hunter: a key no save keeps
			GameState.orbit["g4_probe"] = {"x": 1}
		step()


## One save with the key paths compared. Returns the paths lost by this save.
static func step() -> Array[String]:
	var before: Dictionary = {}
	_paths(GameState.to_dict(), "", 0, before)
	SaveManager.save_game()
	var after: Dictionary = {}
	_paths(GameState.to_dict(), "", 0, after)
	_saves += 1
	_paths_max = maxi(_paths_max, before.size())
	var out: Array[String] = []
	for p: String in before:
		if not after.has(p):
			out.append(p)
			if not _lost.has(p):
				_lost[p] = _saves
				print("%s LOST %s (there before save %d, gone after it)" % [TAG, p, _saves])
	return out


static func _paths(v: Variant, at: String, depth: int, out: Dictionary) -> void:
	if not (v is Dictionary):
		return
	var d: Dictionary = v
	if d.size() > 96 or depth > 5:
		return
	for k: Variant in d:
		var p: String = "%s/%s" % [at, str(k)]
		out[p] = true
		# GameState.orbit is the last save's picture of the world (cargo, bales, cells): below its
		# own keys it differs from save to save by right. Its top-level keys are what a save keeps or drops.
		if at != "/orbit":
			_paths(d[k], p, depth + 1, out)


static func report() -> void:
	print("%s %d saves, up to %d key paths each, %d lost%s" % [TAG, _saves, _paths_max, _lost.size(), "" if _lost.is_empty() else ": " + ", ".join(_lost.keys())])
	print("%s %s" % [TAG, "PASS" if _lost.is_empty() and _saves > 0 else "FAIL"])

extends SceneTree
## O035 (docs/opus/O035.md): final water-only progress with no local Skimmer, on the real globe.
## Runs the shipped boot scene (fresh game on the chosen planet), waits for the globe and sites,
## then:
##  1. ledger: water cells, dirty water cells (globe, every hub region, home region);
##  2. tools as landed (no fixture): Skimmer / Dredger build reasons, Bot Bay, Hover Jets, Lumi on water;
##  3. arrival kit (FIXTURE: Homeward.apply_kit(arrival_kit(k)), what a campaign landing grants) and
##     the same reasons with every balance at 0;
##  4. water-only end state (FIXTURE): every land cell's junk set to 0, water untouched; reads the
##     planet %, the whole-globe share, the HUD fraction and the planet's leave gate.
##
## godot --headless --path . -s res://tools/opus/o035/water_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=<verdance|ochre|tidewell|rime|anvil> --save-dir=o035
##
## Lines: [o035] ... ; final "[o035] RESULT planet=P fail=N" (exit 1 when N > 0).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0
var _fails: int = 0
var _frames: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > 900000:
		print("[o035] TIMEOUT phase=%d" % _phase)
		quit(2)
		return true
	_frames += 1
	if _phase == 0 and _frames % 300 == 0:
		print("[o035] waiting t=%d so=%s why=%s" % [Time.get_ticks_msec() - _t0, str(_so), _why(_so)])
	if _phase == 0:
		_so = _find_slice(root)
		if _so != null and _ready_world(_so):
			_phase = 1
			_run.call_deferred()
	return false


func _ready_world(so: Node) -> bool:
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g) or g.get("site_manager") == null or g.get("field") == null:
		return false
	if so.get("sites") == null:
		return false
	var w: Variant = so.get("w")
	if w == null or (w as Node).get("fleet") == null or (w as Node).get("patch") == null:
		return false
	var tidy: Node = so.get_node_or_null("StartJunkTidy")
	if tidy and tidy.has_method("done") and not bool(tidy.call("done")):
		return false
	return true


func _why(so: Node) -> String:
	if so == null:
		return "no slice"
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g):
		return "no globe"
	if g.get("site_manager") == null or g.get("field") == null:
		return "no sm/field"
	if so.get("sites") == null:
		return "no sites"
	var w: Variant = so.get("w")
	if w == null:
		return "no w"
	if (w as Node).get("fleet") == null:
		return "no fleet"
	if (w as Node).get("patch") == null:
		return "no patch"
	return "tidy"


func _find_slice(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc and sc.get_global_name() == &"SliceOrbit":
		return n
	for c: Node in n.get_children():
		var r: Node = _find_slice(c)
		if r:
			return r
	return null


func _run() -> void:
	for k: int in 30:
		await process_frame
	var led: RefCounted = load("res://tools/opus/o035/water_ledger.gd").new()
	var fails: int = int(led.call("run", _so, _t0))
	quit(1 if fails > 0 else 0)

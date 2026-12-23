extends Node
## Dev: plays the jobs only one of Rime's bases has (rime_jobs.gd) in the real game, without playing up to
## them. Added to the world by `--rime-jobs[=DIR]` (hooks.gd); DIR (absolute) gets pictures of the first
## turns. Flies to each base with a job (`--rime-jobs-at=SITE`: only that one), sets the steps before the
## job done, then follows the card: clears a hex in the way, stands Lumi at the marker, and lets the job do
## the next right thing (use_focus). Half way the job is written to text, read back and built again, as by a
## save and a Continue.
##   godot --headless --path . -- --fresh --save-dir=rime_jobs --planet-start=rime \\
##       --orbit-planet=rime --no-intro --hop-skip --rime-jobs [--rime-jobs-at=1]
## `[rime-jobs] ok / FAIL` lines are its checks; it quits when they are done, 1 after a FAIL.


const FREE_M: float = 1.4

var _fails: int = 0
var _ended: bool = false  # a script error in a visit ends it early without a word
var _world: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	await _seconds(4.0)
	DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	var hp: HubPurpose = OrbitSites.of(_world).purpose
	for entry: Dictionary in HubPlan.entries(hp.planet):
		var site: int = int(entry["site"])
		if DevHooks.has("rime-jobs-at") and site != int(DevHooks.get_f("rime-jobs-at", 4.0)):
			continue
		for step: Dictionary in HubPlan.chain(hp.planet, site):
			if step["do"] == "job":
				_ended = false
				await _visit(hp, site, step)
				_say("%s: walked to the end" % step["id"], _ended)
	print("[rime-jobs] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _visit(hp: HubPurpose, site: int, job: Dictionary) -> void:
	var name_: String = str(job["id"])
	_say("%s: flown to site %d" % [name_, site], await hp.sites.hop_to(site))
	for k: int in 240:
		if hp.site == site and not hp.landmark(site).is_empty():
			break
		await _seconds(0.5)
	var card: Objectives = _world.get("objectives") as Objectives
	card.revealed = true
	card.step = card.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("hub_wake_%d" % int(HubPlan.entry(hp.planet, site)["order"]))
	GameState.flags["objective_step"] = card.step
	_do_before(hp, site, job)
	for k: int in 80:
		if not hp.job_focus().is_empty():
			break
		await _seconds(0.25)
	var asked: Vector2i = HubPlan.job_count(site, job)
	_say("%s: %d pieces of work of %d" % [name_, asked.y, int(job["count"])], asked.y == int(job["count"]))
	await _seconds(2.0)
	var pad: Vector3 = hp.sm.pad_xf(site).origin
	var last: Vector3 = pad
	var walk: float = 0.0
	var turns: int = 400
	var again: bool = false
	var idle: int = 0
	for turn: int in turns:
		var at: Dictionary = hp.job_focus()
		if at.is_empty():
			break
		var done: int = HubPlan.job_count(site, job).x
		var pos: Vector3 = at["pos"]
		walk += last.distance_to(pos)
		last = pos
		if turn == 0:
			_say("%s: the card says '%s'" % [name_, card.current().get("desc", "")], str(at["text"]).begins_with(str(card.current().get("desc", "?"))))
			var marker: Variant = card.waypoint_target()
			_say("%s: the marker stands on the spot" % name_, marker is Vector3 and (marker as Vector3).distance_to(pos) < 1.0)
		if at.has("hex"):
			var field: SphereField = _world.get("field") as SphereField
			_world.get("orbit").get("crews").call("work_cell", int(at["hex"]), 0.0)
			_world.get("orbit").call("on_hex_clean", int(at["hex"]), true)
			await _seconds(0.4)
			if not field.is_clean(int(at["hex"])):
				_say("%s: hex %d cleared" % [name_, int(at["hex"])], false)
				return
		var lumi: Node3D = _world.get("patch") as Node3D
		var up: Vector3 = pos.normalized()
		var side: Vector3 = (pad - pos).slide(up).normalized()
		lumi.global_position = pos + side * FREE_M + up * 0.3
		((_world.get("orbit") as SliceOrbit).cam as SphereCam).reset_frame(side.rotated(up, PI * 0.5))  # both side by side in the picture
		await _seconds(0.8)
		if turn < 4:
			var use: Interactables = _world.get("interactables") as Interactables
			print("[rime-jobs]   %s | %s" % [at["text"], use.prompt(lumi.global_position)])
			await _picture("%s_%d_before" % [name_, turn], pos)
		hp.jobs.call("use_focus")
		await _seconds(0.5)
		var viewer: DocumentView = _world.get("doc_view") as DocumentView
		if viewer.is_open:
			if turn < 2:
				await _picture("%s_page" % name_, pos)
			viewer.close_doc()
			await _seconds(0.5)
		if turn < 4 or HubPlan.job_count(site, job).x == asked.y:
			await _seconds(1.0)
			await _picture("%s_%d_after" % [name_, turn], pos)
		var now: Dictionary = hp.job_focus()
		var moved: bool = HubPlan.job_count(site, job).x != done or now.get("text") != at.get("text") \
				or ((now.get("pos", pos) as Vector3) - pos).length() > 0.3
		idle = 0 if moved else idle + 1
		if idle > 40:  # some turns only wait for a thing to arrive
			_say("%s: 40 turns at '%s' changed nothing" % [name_, at["text"]], false)
			return
		if not again and HubPlan.job_count(site, job).x * 2 >= asked.y and HubPlan.job_count(site, job).x < asked.y:
			again = true
			await _reload(hp, site, name_, job)
	_ended = true
	print("[rime-jobs]   %s: %.0f m from spot to spot" % [name_, walk])
	_say("%s: finished, next is '%s'" % [name_, hp.current_step(site).get("do", "")], HubPlan.job_count(site, job).x == asked.y and hp.current_step(site).get("do") != "job")


## The job's saved state through text and back, and everything built again from it.
func _reload(hp: HubPurpose, site: int, name_: String, job: Dictionary) -> void:
	var had: int = HubPlan.job_count(site, job).x
	hp.jobs.call("_leave")
	HubPlan.state(site)["jobs"] = JSON.parse_string(JSON.stringify(HubPlan.state(site)["jobs"]))
	for k: int in 120:
		await _seconds(0.25)
		if k > 3 and not hp.job_focus().is_empty():
			break
	_say("%s: saved and loaded at %d of %d" % [name_, had, int(job["count"])], HubPlan.job_count(site, job).x == had and not hp.job_focus().is_empty())


## Every step before the job, as if played.
func _do_before(hp: HubPurpose, site: int, job: Dictionary) -> void:
	for step: Dictionary in HubPlan.chain(hp.planet, site):
		match str(step["do"]):
			"job":
				if step["id"] == job["id"]:
					return
			"clean":
				HubPlan.state(site)["clean_best"] = int(step["hexes"])
			"build":
				FarYard.of(_world).build(site, str(step["id"]), true)
			"outposts":
				HubPlan.state(site)["outposts"] = int(step["count"])
			"robot":
				var crew: SphereCrew = hp.so.crews.crew
				var hub: int = int(hp.sm.sites[site]["cell"])
				for k: int in int(step["count"]):
					crew.spawn(str(step.get("kind", "scoopie")), 0, crew.depot_of(hub), hub)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _picture(name_: String, _at: Vector3) -> void:
	var dir: String = DevHooks.get_s("rime-jobs", "")
	if not dir.begins_with("/") or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, name_])


func _say(what: String, ok: bool) -> void:
	_fails += 0 if ok else 1
	print("[rime-jobs] %s %s" % ["ok  " if ok else "FAIL", what])

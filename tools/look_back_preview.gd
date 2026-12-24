extends Node3D
## [look-back] The look back (story/finish/look_back.gd) without the game, for any planet, with
## sample numbers.
##   godot --path . res://tools/look_back_preview.tscn -- --lb-planet=ochre [--lb-green=N] [--quality=1]
##     --lb-shots=T1,T2,.. --lb-out=PREFIX   pictures at those seconds, then quits ("end": all there)
##     --lb-frames=DIR --lb-every=K          every K-th frame with --fixed-fps, then quits
##     --lb-lang=de  --lb-calm (reduced motion)  --lb-long (labels as long as German ones get)
## `--lb-planet=all` does the shots of all five, one after another. Without shots it plays, live.

const IDS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
const LONG: Array[String] = ["Gereinigte Sechseckfelder", "Aufgeweckte Stützpunkte", "Roboter, die hier arbeiten",
	"Herangewachsene Pflanzen", "Fundstücke von diesem Planeten", "Auf diesem Planeten verbrachte Zeit"]
const SAMPLE := {
	"verdance": [[14218, 9, 41, 61240, 27, 88200], ["Rusty", 1204]], "ochre": [[9120, 8, 33, 20411, 12, 40210], ["Pip", 880]],
	"tidewell": [[7310, 7, 29, 18020, 9, 33000], ["Bolt", 640]], "rime": [[10871, 8, 36, 9120, 14, 47900], ["Dot", 912]],
	"anvil": [[18422, 10, 52, 30177, 16, 71300], ["Clank", 1530]]}


func _ready() -> void:
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	if DevHooks.has("lb-lang"):
		TranslationServer.set_locale(DevHooks.get_s("lb-lang", "de"))
	if DevHooks.has("lb-calm"):
		Settings.reduced_motion = true
	_run.call_deferred()


func _run() -> void:
	var want: String = DevHooks.get_s("lb-planet", "ochre")
	for id: String in IDS if want == "all" else [want]:
		await _one(id)
	if DevHooks.has("lb-shots") or DevHooks.has("lb-frames"):
		get_tree().quit()


func _one(id: String) -> void:
	var k: int = Homeward.planet_index(id)
	var green: int = clampi(int(DevHooks.get_f("lb-green", IDS.find(id) + 1)), 1, 5)
	var pct: Dictionary = Homeward.state()["pct"]
	pct.clear()
	pct[id] = 1.0
	for other: String in IDS:  # the first ones in order beside this one
		if pct.size() < green:
			pct[other] = 1.0
	var n: Array = SAMPLE[id][0]
	var keys: Array = [["hexes", LookBack.HEXES], ["bases", LookBack.BASES], ["robots", LookBack.ROBOTS], ["plants", LookBack.PLANTS],
		["finds", LookBack.FINDS], ["time", LookBack.TIME]]
	var rows: Array = []
	for i: int in keys.size():
		rows.append([keys[i][0], LONG[i] if DevHooks.has("lb-long") else tr(keys[i][1]), float(n[i]), "time" if keys[i][0] == "time" else "int"])
	var own: Array[String] = [tr(LookBack.OWN_TRASH).format({"kg": CodexScreen._kg(8412.0)}),
		tr(LookBack.OWN_ROBOT).format({"name": SAMPLE[id][1][0], "kind": "Scoopie"})]
	if DevHooks.has("lb-long"):
		own = ["Du hast eigenhändig 8.412 kg Müll aufgesammelt.", "Dein fleißigster Roboter war Rostlaube der Zweite (Reparaturdrohne)."]
	var shots: PackedStringArray = DevHooks.get_s("lb-shots", "").split(",", false)
	var b := LookBack.open(self, k, {"rows": rows, "own": own}, not shots.is_empty())
	var closed: Array[bool] = [false]
	b.finished.connect(func() -> void: closed[0] = true)
	while not b._ready_to_run:
		await get_tree().process_frame
	if not shots.is_empty():
		for s: String in shots:
			b.show_at(b._end_at + 1.0 if s == "end" else float(s))
			for i: int in 3:
				await RenderingServer.frame_post_draw
			_save("%s_%s_%s.png" % [DevHooks.get_s("lb-out", "/tmp/look_back"), id, s])
		b.close()
	elif DevHooks.has("lb-frames"):
		DirAccess.make_dir_recursive_absolute(DevHooks.get_s("lb-frames", ""))
		var i: int = 0
		var every: int = maxi(1, int(DevHooks.get_f("lb-every", 2.0)))
		while b._t < b._end_at + 1.5:
			await RenderingServer.frame_post_draw
			if i % every == 0:
				_save("%s/%s_%04d.png" % [DevHooks.get_s("lb-frames", ""), id, i])
			i += 1
		b.close()
	while not closed[0]:
		await get_tree().process_frame


func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("[look-back] %s" % path)

extends Node
## Times the off-world stage of the story scenes (story/space_stage.gd): the longest frame while it is built in
## one go, as before 23 Dec 2026, and in pieces, as the scenes in play build it now. 20 s:
##   godot --headless --path . res://tools/scene_freezes/bench.tscn
## Processor work only: what the graphics card's driver adds shows on a real Mac with --hitch and --core-beat=25.

const KINDS: Array[Array] = [["core 25%", "garden", false], ["the Cradle answers", "", true], ["homecoming", "", false]]


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i: int in 30:
		await get_tree().process_frame
	for pieces: bool in [true, false]:  # in pieces first: the other way fills the mesh caches it would profit from
		for kind: Array in KINDS:
			AssetLib._lite.clear()
			AssetLib._lite_by_rid.clear()
			AssetLib._meshes.clear()
			await _time(kind, pieces)
	get_tree().quit()


func _time(kind: Array, pieces: bool) -> void:
	var st := SpaceStage.new()
	st.only = str(kind[1]) if pieces else ""  # before, every scene got all three sets but the Cradle's answer
	st.orbit_only = bool(kind[2])
	st.in_pieces = pieces
	var from: int = Time.get_ticks_usec()
	var last: int = from
	var worst: int = 0
	var frames: int = 0
	add_child(st)
	if pieces:
		st.raise()
	while true:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
		if st.has_set(st._wanted()[-1]):
			break
	print("[stage] %s, %s: longest frame %.0f ms, %d frames, %.0f ms in all" % [kind[0], "in pieces" if pieces else "in one go",
		worst / 1000.0, frames, (last - from) / 1000.0])
	st.queue_free()
	for i: int in 5:
		await get_tree().process_frame

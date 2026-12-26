extends RefCounted
## Optional remarks at the line and after the result. Share the radio's
## ordinary reading time and limits. Nothing in the race waits for us.

const WAIT_S := 8.0  # allow a held tip to finish once the result is gone

var _book := Economy.read_json("res://data/race_lines.json")
var _tag := "race:%d" % get_instance_id()
var _id := ""
var _beat := ""
var _remaining := 0.0


func cancel(world: Node) -> void:
	_remaining = 0.0
	var bar := Subtitles.current
	if is_instance_valid(bar) and bar.world == world and bar.is_inside_tree() and not bar.is_queued_for_deletion():
		bar.dismiss_guide(_tag)


func before(world: Node, id: String) -> void:
	cancel(world)
	# Start now or miss this turn. A queued opening could arrive halfway round.
	var bar := _available(world, id)
	if bar != null and bar.story_toast_ready():
		_say(bar, id, "before")


func closed(world: Node, run: Dictionary, keep: bool) -> void:
	cancel(world)
	# The current finish (including a tie) or timeout. A saved win may be from years ago.
	if keep and run.get("won") is bool:
		_id = str(run["id"])
		_beat = "won" if run["won"] else "retry"
		_remaining = WAIT_S


func tick(world: Node, delta: float, result_time: float) -> void:
	if _remaining <= 0.0 or result_time > 0.0 or delta <= 0.0:
		return
	if is_instance_valid(world) and world.is_inside_tree() and world.get_tree().paused:
		return
	var bar := _available(world, _id)
	if bar != null and not bar.story_toast_ready():
		_remaining -= delta
		return
	_remaining = 0.0
	if bar != null:
		_say(bar, _id, _beat)


func _available(world: Node, id: String) -> Subtitles:
	if not Settings.subtitles_enabled or InputGuard.away or Loader.active:
		return null
	if Subtitles.chat_up or Subtitles.film_holds_toasts or Subtitles.race_holds:
		return null
	if not is_instance_valid(world) or not world.is_inside_tree() or world.is_queued_for_deletion():
		return null
	var bar := Subtitles.current
	if not is_instance_valid(bar) or bar.world != world or not bar.is_inside_tree() or bar.is_queued_for_deletion():
		return null
	if world.get_tree().paused or world.get("launching") == true or StoryScene.taken(world) or YardGames.on_screen(world):
		return null
	var sites := OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.flying:
		return null
	var row: Dictionary = _book.get(id, {})
	match row.get("speaker"):
		"glim":
			return bar if Settings.companion_chats and Glim.is_found() else null
		"wren":
			return bar if SignalTower.tier() > 0 else null
	return null


func _say(bar: Subtitles, id: String, beat: String) -> void:
	var row: Dictionary = _book[id]
	var cue: Dictionary = row.get(beat, {})
	bar.queue_line(tr(str(cue.get("text", ""))), str(row["speaker"]), _tag)

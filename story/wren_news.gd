class_name WrenNews
extends Node
## One detail about this landing's shift. The normal receipt still shows
## the planet percentage and pay even if WREN never gets a quiet turn.

const HOUR_S := 3600.0
const QUIET_S := 12.0
const EXPIRE_S := 120.0

var _flags: Dictionary
var _planet: String
var _line: String
var _voice: Wren
var _age := 0.0
var _poll := 0.0
var _quiet := 0.0


## RemoteProgress.arrive returns elapsed play time before boosts or easing.
## SphereWork counts only whole hexes actually cleared, including water.
static func report(result: Dictionary, sm: SiteManager = null) -> String:
	var elapsed: Variant = result.get("elapsed")
	var cells: Variant = result.get("cells")
	if not (elapsed is float or elapsed is int) or not is_finite(float(elapsed)) or float(elapsed) <= HOUR_S:
		return ""
	if not cells is int or cells <= 0:
		return ""
	var yard := _leader(result, sm)
	if not yard.is_empty():
		return TranslationServer.translate("The crew at %s cleared the most hexes, Lumi.") % yard
	if cells == 1:
		return TranslationServer.translate("Lumi, your crew cleared one more hex.")
	return TranslationServer.translate("Your crew cleared %d more hexes, Lumi.") % cells


## Hub numbers on the shift are globe cells, not indices in the town plan.
## A tie, a lone worker or an obsolete site gets the total instead.
static func _leader(result: Dictionary, sm: SiteManager) -> String:
	if not is_instance_valid(sm) or not result.get("hubs") is Array:
		return ""
	var top := 0
	var winner := -1
	var total := 0
	for row: Variant in result["hubs"]:
		if not row is Dictionary or not row.get("cells") is int or row.cells < 0 or not row.get("hub") is int:
			return ""
		var count: int = row.cells
		total += count
		if count > top:
			top = count
			winner = row.hub
		elif count == top:
			winner = -1
	if winner < 0 or top == total or total != result["cells"]:
		return ""
	for i: int in sm.sites.size():
		if sm.sites[i].get("cell") == winner:
			return HubPlan.hub_name(sm.planet_id, i)
	return ""


static func offer(world: Node, result: Dictionary, sm: SiteManager) -> void:
	var line := report(result, sm)
	if line.is_empty() or not is_instance_valid(world) or world.get_node_or_null("WrenNews"):
		return
	var voice := world.get("wren") as Wren
	if not voice or not voice.heard():
		return
	var news := WrenNews.new()
	news.name = "WrenNews"
	news._flags = GameState.flags
	news._planet = PlanetSteps.planet()
	news._line = line
	news._voice = voice
	world.add_child(news)


func _same_visit() -> bool:
	var world := get_parent()
	return is_inside_tree() and not is_queued_for_deletion() and not world.is_queued_for_deletion() \
		and is_same(_flags, GameState.flags) and PlanetSteps.planet() == _planet and world.get("launching") != true \
		and is_instance_valid(_voice) and not _voice.is_queued_for_deletion() and _voice.is_inside_tree() \
		and _voice.world == world and world.get("wren") == _voice


func _clear(waiting: int) -> bool:
	var world := get_parent()
	var bar := Subtitles.current
	if InputGuard.away or Loader.active or world.get("building") == true or world.get_tree().paused or BloomFinale.wrapping_up \
			or not _voice.heard() \
			or _voice._cooldown > 0.0 or _voice.queued() != waiting or not GameState.flags.get("wren_briefed", false) \
			or not is_instance_valid(bar) or bar.is_queued_for_deletion() or bar.world != world \
			or not _voice.line_out.is_connected(bar.show_line) \
			or Subtitles.chat_up or not bar.story_toast_ready():
		return false
	var sites := OrbitSites.of(world)
	var home := HomewardDirector.of(world)
	return not (sites and sites.hop and sites.hop.flying) and not (home and (home._busy or not home._queue.is_empty())) \
		and not StoryScene.taken(world) and not Races.on_screen(world) and not CdFinds.reading_first_card(world) \
		and Surprises.on(world) == ""


func _process(delta: float) -> void:
	if not _same_visit():
		queue_free()
		return
	if InputGuard.away or Loader.active or get_parent().get("building") == true:
		_poll = 0.0
		_quiet = 0.0
		return
	_age += delta
	if _age >= EXPIRE_S:
		queue_free()
		return
	_poll += delta
	if _poll < 0.5:
		return
	_quiet = _quiet + minf(_poll, 1.0) if _clear(0) else 0.0
	_poll = 0.0
	if _quiet >= QUIET_S:
		set_process(false)
		_voice.speak(_line, _voice.stage(), false, _keep, queue_free)


## A film can start after we ask but before WREN runs. Give his slot
## back immediately, then wait for another whole quiet interval.
func _keep() -> bool:
	if not _same_visit():
		queue_free()
		return false
	if _clear(1):
		return true
	_quiet = 0.0
	set_process(true)
	return false

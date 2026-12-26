extends GutTest
## The first CD and Lumi's one-off thought both want the space below the money.


class QuietLumi extends Patch:
	func _ready() -> void:
		set_physics_process(false)


class Chat extends Banter:
	func play_free() -> bool:
		return true


class Yard extends Node3D:
	var patch: Patch
	var music: Node


var _saved: Array
var _view: SubViewport
var _world: Yard
var _chat: Chat
var _bar: Subtitles
var _cd: CdFinds


func before_each() -> void:
	var deck := Tunes.director()
	_saved = [GameState.flags, Subtitles.current, Subtitles.chat_up, SaidLately.lines.duplicate(),
			Tunes.file_override, deck.get("listener") if deck else null, Settings.bubble_names]
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true}}
	Tunes.file_override = {"sunbaked": true}
	Subtitles.chat_up = false
	Settings.bubble_names = false
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	add_child(_view)
	_world = Yard.new()
	_view.add_child(_world)
	var cam := Camera3D.new()
	_world.add_child(cam)
	cam.make_current()
	_world.patch = QuietLumi.new()
	_world.add_child(_world.patch)
	_world.patch.position = cam.project_position(Vector2(362, 235), 4.0) - Vector3.UP * ThoughtBubble.LUMI_HEAD_M
	_bar = Subtitles.new()
	_world.add_child(_bar)
	_bar.set_process(false)
	_chat = Chat.new()
	_chat.name = "Banter"
	_chat.world = _world
	_world.add_child(_chat)
	_chat.set_process(false)
	_world.music = Node.new()
	_world.add_child(_world.music)
	_cd = CdFinds.new()
	_cd.world = _world
	_world.music.add_child(_cd)
	_cd.set_process(false)


func after_each() -> void:
	_view.free()
	GameState.flags = _saved[0]
	Subtitles.current = _saved[1]
	Subtitles.chat_up = _saved[2]
	SaidLately.lines.assign(_saved[3])
	Tunes.file_override = _saved[4]
	var deck := Tunes.director()
	if deck:
		deck.set("listener", _saved[5])
	Settings.bubble_names = _saved[6]


func test_one_frame_at_720p_gives_the_thought_first_turn(card_first: bool = use_parameters([true, false])) -> void:
	if card_first:
		_cd._show_card(Tunes.first_cd_text("sunbaked"))
	assert_true(_chat.at_once("bin_burp"))
	if not card_first:
		_cd._show_card(Tunes.first_cd_text("sunbaked"))
	var bubble := _chat.bubble
	assert_false(Subtitles.chat_up, "One-off thoughts leave the message bar free.")
	assert_eq(bubble.text(), tr(str(Banter._by_id("bin_burp")["beats"][0]["lumi"])))
	assert_false(CdFinds.reading_first_card(_world))
	assert_true(bool(Tunes.st().get("card_due")))
	if card_first:
		assert_false(_cd._card_tween.is_running())
	bubble._fade.custom_step(ThoughtBubble.FADE_S + 0.01)
	await wait_process_frames(2)
	assert_true(bubble._glass.is_visible_in_tree())
	var words := bubble.rect()
	_chat._play(0.1)
	_cd._process(0.125)
	assert_false(CdFinds.reading_first_card(_world))
	_chat._play(_chat._left + 0.01)
	assert_eq(bubble.text(), "")
	assert_true(bubble.visible, "The last line is still fading.")
	_cd._process(0.125)
	assert_false(CdFinds.reading_first_card(_world))
	bubble._fade.custom_step(ThoughtBubble.FADE_S + 0.01)
	_cd._process(0.125)
	assert_false(bubble.visible)
	assert_true(CdFinds.reading_first_card(_world))
	assert_true(_cd._card_tween.is_running())
	_cd._card_tween.custom_step(0.35)
	assert_false(Tunes.st().has("card_due"))
	await wait_process_frames(2)
	var panel := _cd._card_label.get_parent().get_parent() as PanelContainer
	assert_true(panel.is_visible_in_tree())
	assert_true(words.intersects(panel.get_global_rect()), "Both really do need the same space.")
	assert_eq(_cd._card_label.text, Tunes.first_cd_text("sunbaked"))
	_cd._card_tween.custom_step(10.0)
	await wait_process_frames(2)
	assert_false(CdFinds.reading_first_card(_world))
	assert_false(bubble.visibility_changed.is_connected(_cd._yield_card))


func test_a_find_or_goal_notice_finishes_before_the_cd(kind: String = use_parameters(["story", "goal"])) -> void:
	_bar.queue_toast("A new item.", kind)
	_cd._show_card(Tunes.first_cd_text("sunbaked"))
	assert_true(_bar.needs_bar())
	assert_false(CdFinds.reading_first_card(_world))
	for step: int in 200:
		_bar._process(0.125)
		_cd._process(0.125)
		if CdFinds.reading_first_card(_world):
			break
	assert_eq(_bar.shown_log.size(), 1)
	assert_false(_bar.needs_bar())
	assert_true(CdFinds.reading_first_card(_world))


func test_pinned_goal_cannot_wait_so_the_bubble_moves() -> void:
	var goal := Rect2(880, 24, 376, 220)
	var view := _view.get_visible_rect()
	var box := Vector2(240, 60)
	for head: Vector2 in [Vector2(780, 205), Vector2(1200, 185)]:
		var old := ThoughtBubble.corner(head, box, view.size, "juno")
		assert_true(Rect2(old, box).intersects(goal))
		var at := ThoughtBubble.beside_goal(head, box, view.size, "juno", goal)
		assert_false(Rect2(at, box).intersects(goal))
		assert_false(Rect2(at, box).has_point(head))
		assert_true(view.encloses(Rect2(at, box)))
	var lumi := Vector2(352, 120)
	var tall_goal := Rect2(780, 24, 476, 412)
	var big := Vector2(422, 272)
	var bounds := Rect2(ThoughtBubble.beside_goal(lumi, big, view.size, "lumi", tall_goal), big)
	assert_false(bounds.intersects(tall_goal))
	assert_false(bounds.has_point(lumi))
	assert_true(view.encloses(bounds))

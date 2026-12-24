extends GutTest
## Final check of f4181369, part "screens": the Codex page with a picture whose height follows its width.
## With the scroll bar the pane is narrower, so the picture is lower and the bar is not needed; without
## the bar the pane is wider, the picture higher and the bar is needed. In the game that goes round and
## round inside one frame. Here it can not hang: after LIMIT turns the test holds the bar in place.
## On f4181369 both tests should fail. They pass when the pane's width no longer depends on the bar
## (vertical_scroll_mode = SCROLL_MODE_RESERVE in CodexScreen.split) or the picture's height does not
## depend on the pane's width. Written by reading only, not run yet.

const VIEW := Vector2i(1280, 720)  # every 16:9 screen at interface scale 1
const LIMIT: int = 60  # a page that settles needs two or three turns

var _was_enabled: bool
var _flags: Dictionary
var _inset: float
var _shell: SubViewport
var _seen: int = 0
var _pane_h: float = 0.0
var _bar_w: float = 0.0
var _loops: Array[String] = []  # never came to rest at VIEW
var _lower: Array[String] = []  # lower with the bar than without it: loops at some window height


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false
	_flags = GameState.flags.duplicate(true)
	_inset = JunoHub.inset
	JunoHub.inset = JunoHub.BAR_TOP + JunoHub.BAR_H + 8.0  # opened with Juno's button
	await _walk()


func after_all() -> void:
	JunoHub.inset = _inset
	GameState.flags = _flags
	SaveManager.enabled = _was_enabled
	if is_instance_valid(_shell):
		_shell.queue_free()
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _walk() -> void:
	_shell = SubViewport.new()
	_shell.size = VIEW
	add_child(_shell)
	var book := CodexScreen.new()
	_shell.add_child(book)
	await _frames(2)
	GameState.flags["codex"] = []
	GameState.flags.erase("codex_lesson")
	book.open_screen("codex")
	var dv := book._d_name.get_parent() as VBoxContainer
	var pane := dv.get_parent() as ScrollContainer
	var own_mode: ScrollContainer.ScrollMode = pane.vertical_scroll_mode  # the one the game uses
	pane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS  # before the first layout: no loop yet
	var keys: Array = []
	for e: Dictionary in Codex.entries():
		keys.append(e["key"])
	GameState.flags["codex"] = keys
	await _frames(4)
	_pane_h = pane.size.y
	for e: Dictionary in Codex.shown():
		var key: String = str(e["key"])
		if not CodexArt.has(key):
			continue
		book._show_entry(e)
		await _frames(3)  # the picture before is gone, the new one has its size
		if not book._d_art.visible:
			continue
		_seen += 1
		var narrow: float = dv.get_combined_minimum_size().y
		var narrow_w: float = dv.size.x
		pane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		await _frames(2)
		var wide: float = dv.get_combined_minimum_size().y
		_bar_w = dv.size.x - narrow_w
		var note: String = "%s %d without the bar, %d with it" % [key, roundi(wide), roundi(narrow)]
		# From here on as the game has it.
		var box := book._d_art.get_child(0) as Control
		var turns: Array[int] = [0]
		var count: Callable = func() -> void:
			turns[0] += 1
			if turns[0] == LIMIT:
				pane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		box.resized.connect(count)
		pane.vertical_scroll_mode = own_mode
		await _frames(3)
		box.resized.disconnect(count)
		if turns[0] >= LIMIT:
			_loops.append(note)
		if own_mode == ScrollContainer.SCROLL_MODE_AUTO and wide > narrow + 0.5:
			_lower.append(note)
		pane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	book.close_screen()
	gut.p("Codex pane %d px high, the bar takes %d px; %d entries with a picture" % [roundi(_pane_h), roundi(_bar_w), _seen])
	gut.p("Never at rest at %s: %s" % [VIEW, "; ".join(_loops)])
	gut.p("Lower with the bar than without it: %d" % _lower.size())


func _ready_to_judge() -> bool:
	if _seen == 0:
		pending("no Codex pictures in this checkout (import first)")
		return false
	assert_gt(_seen, 20, "set-up: entries with a picture")
	assert_gt(_pane_h, 100.0, "set-up: the page is laid out")
	return true


func test_every_codex_page_comes_to_rest_at_1280x720() -> void:
	if _ready_to_judge():
		assert_eq(_loops, [] as Array[String], "these pages turn in a circle inside one frame")


## The same for all other window sizes, interface scales and languages: a page that gets lower when the
## bar appears has a pane height at which it can not come to rest.
func test_the_scroll_bar_never_makes_a_codex_page_lower() -> void:
	if _ready_to_judge():
		assert_eq(_lower.size(), 0, "entries that are lower with the bar than without it, e.g. %s" % ", ".join(_lower.slice(0, 5)))

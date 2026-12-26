extends PanelContainer
## The goal the player pinned at the workbench or the Bot Bay: its name, what it still costs and a
## bar that fills while they earn. One pin at a time, kept in GameState.flags (so in the save) as
## the row's tab and id. The row itself is read back from the bench's own lists, so the name, the
## price and the language are always the current ones. Bought: the pin goes away by itself.

const FLAG := "pinned_goal"
const READ_S: float = 2.0
const W: float = ObjectiveCard.W

var world: Node
var _row: Dictionary = {}
var _sig: String = "?"
var _read_t: float = 0.0
var _name: Label
var _cost: BenchKit.CostRow
var _state: Label
var _bar: Control
var _share: float = 0.0


static func pin(tab: String, id: String) -> void:
	var level := GameState.level_of(id) if Economy.upgrade_defs.has(id) else 0
	GameState.flags[FLAG] = {"tab": tab, "id": id, "level": level}


static func clear() -> void:
	GameState.flags.erase(FLAG)


static func current() -> Dictionary:
	var p: Variant = GameState.flags.get(FLAG)
	if not (p is Dictionary and p.get("tab") is String and p.get("id") is String):
		return {}
	if p["tab"] == "build":  # a save from when the workbench had a Build tab: those rows are Upgrades rows now
		p["tab"] = "patch"
	return p


static func is_pinned(tab: String, id: String) -> bool:
	var p := current()
	return p.get("tab") == tab and p.get("id") == id


## The pinned row as its own list shows it, always for one level. {} while that list has no such
## row (another planet, a machine not built yet).
static func find_row(w: Node) -> Dictionary:
	var p := current()
	if p.is_empty():
		return {}
	var keep := BenchLists.amount
	BenchLists.amount = 1
	var rows: Array = []
	match str(p.tab):
		"patch":
			rows = BenchLists.upgrades(w)
		"research":
			rows = BenchLists.research()
		"bots":
			rows = BenchBots.rows(w.get("fleet") as Fleet if w else null, Callable())
	BenchLists.amount = keep
	for row: Dictionary in rows:
		if str(row.id) == str(p.id):
			return row
	return {}


## Bought since it was pinned: finished, or a level higher.
static func reached(row: Dictionary) -> bool:
	if row.get("state") == "done" or row.has("refund_tip"):
		return true
	var id := str(current().get("id", ""))
	return Economy.upgrade_defs.has(id) and GameState.level_of(id) > int(current().get("level", 0))


## How much of a price the player holds, 0..1: the currency they are furthest from.
static func share(price: Dictionary) -> float:
	var out := 1.0
	var bill := Currencies.fold(price)
	for id: String in Currencies.IDS:
		var need := float(bill.get(id, 0.0))
		if need > 0.0:
			out = minf(out, GameState.get_currency(id).to_float() / need)
	return clampf(out, 0.0, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	ObjectiveCard.quiet_frame(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	_name = UITheme.label("", HudReadable.PX_BODY, ObjectiveCard.PAPER)
	ObjectiveCard.lettering(_name)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_cost = BenchKit.CostRow.new(16, HudReadable.PX_BODY)
	top.add_child(_cost)
	_state = UITheme.label("", HudReadable.PX_BODY, ObjectiveCard.ACCENT)
	ObjectiveCard.lettering(_state)
	top.add_child(_state)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 3)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(func() -> void:
		_bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), Color(ObjectiveCard.ACCENT, 0.2))
		_bar.draw_rect(Rect2(0, 0, _bar.size.x * _share, _bar.size.y), ObjectiveCard.ACCENT))
	box.add_child(_bar)
	visible = false
	if DevHooks.has("bench-pin"):  # dev (shots): --bench-pin=TAB:ID
		var spec := DevHooks.get_s("bench-pin", "").split(":")
		pin(spec[0], spec[-1])
	EventBus.upgrade_bought.connect(func(_id: String, _level: int) -> void: _read_t = 0.0)


## HUD, every frame. The row is read again only now and then: the lists walk every upgrade.
func tick(delta: float) -> void:
	var p := current()
	if p.is_empty():
		_row = {}
		_sig = ""
		visible = false
		return
	_read_t -= delta
	var sig := "%s|%s|%s" % [p.tab, p.id, TranslationServer.get_locale()]
	if sig != _sig or _read_t <= 0.0:
		_sig = sig
		_read_t = READ_S
		_row = find_row(world)
		if reached(_row):
			clear()
			visible = false
			return
	visible = not _row.is_empty()
	if not visible:
		return
	var price: Dictionary = _row.get("price", {})
	var now := share(price)
	if not is_equal_approx(now, _share):
		_share = now
		_bar.queue_redraw()
	var locked: bool = _row.get("state") == "locked"
	var ready: bool = not locked and now >= 1.0
	var need := str(_row.get("requires", "")) if locked and _row.get("cat", "") == "lumi" else ""
	_name.text = str(_row.get("name", "")) + ("\n" + need if not need.is_empty() else "")
	_cost.visible = not locked and not ready
	_cost.set_cost(price)
	_state.visible = locked or ready
	_state.text = tr("Locked") if locked else tr("Ready to buy")

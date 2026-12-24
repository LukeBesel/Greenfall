class_name ReadLog
extends Node
## Dev: everything a player can read, in the order it comes up (--read-log). It watches the screen,
## not the senders: every visible text on every layer (banners, letters, prompts, films, menus, the
## goal card, WREN and Juno line by line), so nothing has to be told to it.
##   godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=6 --read-log
## Lines: "[read]  12.3 min  LAYER: text". A text is written once each time it comes up; a change of
## numbers alone is not news. A screen with many texts (a menu) is one line with " | " between them.
## Layers count as the player sees them: a hidden or faded one is not read. The game world's own
## floating labels (Label3D) come as "world".
## --read-log-menus also writes what is new inside a menu that stays open (a list scrolled, a tab).

const TAG := "[read]"
const POLL_S: float = 0.25   # real seconds, so a short line at a high time scale is still caught
const FADED: float = 0.35    # a text fainter than this is not on screen yet
const AGAIN_S: float = 2.0   # play seconds a text may flicker off and on and still be the same showing

static var _me: ReadLog

var _layers: Array[CanvasLayer] = []
var _labels: Array[Label3D] = []
var _up: Dictionary = {}     # "layer|text" -> play second it was last seen
var _open: Dictionary = {}   # layer id -> true while it shows anything
var _t: float = 0.0


## One for the whole run: the world is rebuilt after Continue, the log goes on.
static func attach(tree: SceneTree) -> void:
	if _me != null:
		return
	_me = ReadLog.new()
	_me.name = "ReadLog"
	_me.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_me)


func _ready() -> void:
	get_tree().node_added.connect(_seen)
	for n: Node in get_tree().root.find_children("*", "", true, false):
		_seen(n)


func _seen(n: Node) -> void:
	if n is CanvasLayer:
		_layers.append(n)
	elif n is Label3D:
		_labels.append(n)


func _process(delta: float) -> void:
	_t -= delta / maxf(Engine.time_scale, 0.001)
	if _t > 0.0:
		return
	_t = POLL_S
	poll(float(GameState.stats.get("time_played", 0.0)))


func poll(now: float) -> void:
	_layers.assign(_layers.filter(func(l: Variant) -> bool: return is_instance_valid(l)))
	_labels.assign(_labels.filter(func(l: Variant) -> bool: return is_instance_valid(l)))
	for l: CanvasLayer in _layers:
		var texts: PackedStringArray = []
		if l.is_inside_tree() and l.visible:
			for c: Node in l.get_children():
				read(c, 1.0, texts)
		_note(layer_name(l), l.get_instance_id(), texts, now)
	var world: PackedStringArray = []
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		for l3: Label3D in _labels:
			if l3.is_visible_in_tree() and l3.modulate.a > FADED and l3.text != "" \
					and l3.global_position.distance_to(cam.global_position) < 25.0 and not cam.is_position_behind(l3.global_position):
				world.append(clean(l3.text))
	_note("world", 0, world, now)


func _note(layer: String, id: int, texts: PackedStringArray, now: float) -> void:
	var was_open: bool = _open.get(id, false)
	_open[id] = not texts.is_empty()
	var fresh: PackedStringArray = []
	for t: String in texts:
		var key: String = "%s|%s" % [layer, numberless(t)]
		if not _up.has(key) or now - float(_up[key]) > maxf(AGAIN_S, POLL_S * 3.0 * Engine.time_scale) or now < float(_up[key]):
			fresh.append(t)
		_up[key] = now
	if fresh.is_empty():
		return
	if texts.size() > 24 and was_open and not DevHooks.has("read-log-menus"):  # a menu already read
		return
	print("%s %5.1f min  %s: %s" % [TAG, now / 60.0, layer, " | ".join(fresh)])


## The visible texts under `n`, in tree order. `alpha` is what the parents leave of it.
static func read(n: Node, alpha: float, out: PackedStringArray) -> void:
	if n is CanvasLayer or n is Window:
		return  # its own layer
	if n is CanvasItem:
		var ci := n as CanvasItem
		alpha *= ci.modulate.a
		if not ci.visible or alpha <= FADED:
			return
		var text: String = ""
		if n is Label:
			var l := n as Label
			text = l.text if l.visible_characters < 0 else l.text.left(l.visible_characters)
		elif n is RichTextLabel:
			text = (n as RichTextLabel).get_parsed_text()
		elif n is Button:
			text = (n as Button).text
		text = clean(text)
		if text != "" and ci.self_modulate.a * alpha > FADED:
			out.append(text)
	for c: Node in n.get_children():
		read(c, alpha, out)


static func clean(text: String) -> String:
	return " ".join(text.strip_edges().split("\n", false)).strip_edges()


## A text with its numbers taken out: "cubes 7 / 35" and "cubes 11 / 35" are one text.
static func numberless(text: String) -> String:
	var out: String = ""
	for i: int in text.length():
		var c: String = text[i]
		if c.is_valid_int():
			if not out.ends_with("#"):
				out += "#"
		elif not (c in [".", ","] and out.ends_with("#")):
			out += c
	return out


static func layer_name(l: CanvasLayer) -> String:
	var s: Script = l.get_script() as Script
	return s.resource_path.get_file().get_basename() if s and s.resource_path != "" else str(l.name).trim_prefix("@")

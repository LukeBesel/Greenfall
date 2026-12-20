extends SceneTree
## X008: load every script named after "--" and report the ones that fail to compile.
## godot --headless --path <tree> -s res://tools/opus/x008/parse_check.gd -- a.gd b.gd ...
var _done := false


func _process(_dt: float) -> bool:
	if _done:
		return true
	_done = true
	var bad := 0
	var n := 0
	for p: String in OS.get_cmdline_user_args():
		if not p.ends_with(".gd"):
			continue
		n += 1
		var s: Variant = load("res://" + p)
		if s == null or not (s is GDScript) or not (s as GDScript).can_instantiate():
			bad += 1
			print("[x008-parse] BAD ", p)
	print("[x008-parse] %d scripts, %d bad" % [n, bad])
	quit(1 if bad > 0 else 0)
	return false

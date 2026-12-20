extends Node
## O058: after the game settles, list every autoload/SceneTree connection whose
## (signal, script, method) appears more than once, with the distinct target objects.
var _t := 0.0
var _done := false


func _process(delta: float) -> void:
	var s := get_tree().current_scene
	if s == null or s.scene_file_path != "res://scenes/slice.tscn" or Loader.busy():
		_t = 0.0
		return
	_t += delta
	if _t < 8.0 or _done:
		return
	_done = true
	var srcs := {"@SceneTree": get_tree(), "@root": get_tree().root, "@Input": Input}
	for n: Node in get_tree().root.get_children():
		if n != s and n != self:
			srcs[str(n.name)] = n
	for name: String in srcs:
		var src: Object = srcs[name]
		for sig: Dictionary in src.get_signal_list():
			var seen := {}
			for c: Dictionary in src.get_signal_connection_list(sig["name"]):
				var cb: Callable = c["callable"]
				var o: Object = cb.get_object()
				var sc: Script = o.get_script() if o != null else null
				var k := "%s::%s" % [sc.resource_path if sc else (o.get_class() if o else "?"), cb.get_method()]
				if not seen.has(k):
					seen[k] = []
				(seen[k] as Array).append(o)
			for k: String in seen:
				var objs: Array = seen[k]
				if objs.size() > 1:
					var same := 0
					for i: int in objs.size():
						for j: int in range(i + 1, objs.size()):
							if objs[i] == objs[j]:
								same += 1
					print("[o058-dup] %s.%s %s x%d same_object_pairs=%d" % [name, sig["name"], k, objs.size(), same])
	get_tree().quit(0)

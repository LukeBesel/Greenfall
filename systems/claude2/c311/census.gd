extends RefCounted
## [C311-C315] Long-session resource census (Claude 2, docs/claude2/C311.md). Pure reading: it never
## changes the game. Ideas and the static-container walk follow opus/O053 (retain_sampler.gd,
## 5fee6148) and opus/O058 (census.gd, 9cfdebd9); this one adds what C311-C315 need:
## - audio players anywhere in the tree (by owner script, bus, playing) and Audio's own holds,
## - duplicate subscriptions (same signal, same target object, same method or lambda source),
## - the series classifier (flat / saturating / linear / noisy) with an explicit noise bound.

const MON := {
	"objects": Performance.OBJECT_COUNT,
	"nodes": Performance.OBJECT_NODE_COUNT,
	"resources": Performance.OBJECT_RESOURCE_COUNT,
	"orphans": Performance.OBJECT_ORPHAN_NODE_COUNT,
	"mem_static": Performance.MEMORY_STATIC,
}


static func script_key(o: Object) -> String:
	if o == null:
		return "null"
	var s: Script = o.get_script() as Script
	if s == null:
		return o.get_class()
	if s.resource_path != "":
		return s.resource_path.get_file()
	return "<inline %s>" % o.get_class()


static func rss_bytes() -> int:
	var f := FileAccess.open("/proc/self/statm", FileAccess.READ)
	if f == null:
		return 0
	var parts := f.get_line().strip_edges().split(" ")
	return int(parts[1]) * 4096 if parts.size() > 1 else 0


static func _is_autoload(n: Node) -> bool:
	return ProjectSettings.has_setting("autoload/" + String(n.name))


## Every node under `top`: total, by engine class, by nearest scripted ancestor ("anchor").
## `skip` names script files whose subtrees are counted under one bucket each (e.g. the junk view,
## whose growth O053 already explains) so the rest of the tree can be read on its own.
static func tree(top: Node, skip: PackedStringArray = PackedStringArray()) -> Dictionary:
	var by_class: Dictionary = {}
	var by_anchor: Dictionary = {}
	var skipped: Dictionary = {}
	var total := 0
	var stack: Array = [[top, "root", ""]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		total += 1
		var anchor: String = e[1]
		var bucket: String = e[2]
		var sk := ""
		if n.get_script() != null:
			sk = script_key(n)
			anchor = sk
			if bucket == "" and sk in skip:
				bucket = sk
		if bucket != "":
			skipped[bucket] = int(skipped.get(bucket, 0)) + 1
		else:
			var c := n.get_class()
			by_class[c] = int(by_class.get(c, 0)) + 1
			by_anchor[anchor] = int(by_anchor.get(anchor, 0)) + 1
		for ch: Node in n.get_children(true):
			stack.append([ch, anchor, bucket])
	return {"total": total, "by_class": by_class, "by_anchor": by_anchor, "skipped": skipped}


## Every AudioStreamPlayer / 2D / 3D in the tree: total, playing, by "owner script|bus", plus the
## Audio autoload's own holds (what a cancelled film could leave behind).
static func audio(t: SceneTree) -> Dictionary:
	var total := 0
	var playing := 0
	var paused := 0
	var by_owner: Dictionary = {}
	var playing_by_owner: Dictionary = {}
	for n: Node in t.root.find_children("*", "", true, false):
		if not (n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D):
			continue
		total += 1
		var p: Node = n.get_parent()
		while p != null and p.get_script() == null:
			p = p.get_parent()
		var k := "%s|%s" % [script_key(p) if p else "root", str(n.get("bus"))]
		by_owner[k] = int(by_owner.get(k, 0)) + 1
		if bool(n.get("playing")):
			playing += 1
			playing_by_owner[k] = int(playing_by_owner.get(k, 0)) + 1
			if bool(n.get("stream_paused")):
				paused += 1
	var au: Node = t.root.get_node_or_null("Audio")
	var d := {"players": total, "playing": playing, "playing_paused": paused, "by_owner": by_owner,
		"playing_by_owner": playing_by_owner}
	if au:
		d["film_plays"] = bool(au.get("film_plays"))
		d["world_paused"] = bool(au.call("is_world_paused"))
		d["world_holds"] = (au.get("_world_holds") as Dictionary).keys() if au.get("_world_holds") is Dictionary else []
		d["hush_by"] = (au.get("_hush_by") as Dictionary).keys() if au.get("_hush_by") is Dictionary else []
		d["held"] = (au.get("_held") as Array).size() if au.get("_held") is Array else -1
		d["loop_players"] = (au.get("_loop_players") as Dictionary).size() if au.get("_loop_players") is Dictionary else -1
		d["once_said"] = (au.get("_once_said") as Dictionary).size() if au.get("_once_said") is Dictionary else -1
		d["music_hushed"] = bool(au.call("is_music_hushed"))
	var subs: Script = load("res://ui/subtitles.gd")
	d["film_holds_toasts"] = bool(subs.get("film_holds_toasts"))
	d["time_scale"] = Engine.time_scale
	d["tree_paused"] = t.paused
	return d


## A stable label for a callable's target: lambdas carry their source line when the engine gives it.
static func _cb_key(cb: Callable) -> String:
	var o: Object = cb.get_object()
	return "%s:%s%s" % [script_key(o), cb.get_method(), " (lambda)" if cb.is_custom() else ""]


## Connections on `src` (every signal): "Src.signal -> target:method" counts, and duplicates (the
## same signal on the same target object with the same method name connected more than once).
static func _connections(src: Object, label: String, out: Dictionary, dups: Dictionary) -> void:
	for sig: Dictionary in src.get_signal_list():
		var per_obj: Dictionary = {}
		for con: Dictionary in src.get_signal_connection_list(StringName(sig["name"])):
			var cb: Callable = con["callable"]
			var key := "%s.%s -> %s" % [label, sig["name"], _cb_key(cb)]
			out[key] = int(out.get(key, 0)) + 1
			if cb.is_custom():
				continue  # lambdas: distinct per bind (counted in `detail`, followed over time)
			var o: Object = cb.get_object()
			var ok := "%s|%d|%s|%s" % [key, o.get_instance_id() if o else 0, cb.get_method(), str(cb.get_bound_arguments())]
			per_obj[ok] = int(per_obj.get(ok, 0)) + 1
		for ok: String in per_obj:
			if int(per_obj[ok]) > 1:
				var key2 := ok.get_slice("|", 0)
				dups[key2] = int(dups.get(key2, 0)) + int(per_obj[ok]) - 1


## Listeners on the long-lived emitters (autoloads, the SceneTree, the root window, Input,
## TranslationServer), and optionally on every node of the current scene (`deep`).
static func listeners(t: SceneTree, deep: bool = false) -> Dictionary:
	var out: Dictionary = {}
	var dups: Dictionary = {}
	for n: Node in t.root.get_children():
		if _is_autoload(n):
			_connections(n, String(n.name), out, dups)
	_connections(t, "SceneTree", out, dups)
	_connections(t.root, "Root", out, dups)
	_connections(Input, "Input", out, dups)
	_connections(TranslationServer, "TranslationServer", out, dups)
	var total := 0
	for k: String in out:
		total += int(out[k])
	var scene_dups: Dictionary = {}
	if deep and t.current_scene:
		var scene_out: Dictionary = {}
		var stack: Array[Node] = [t.current_scene]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			_connections(n, script_key(n), scene_out, scene_dups)
			stack.append_array(n.get_children())
	return {"total": total, "detail": out, "dups": dups, "scene_dups": scene_dups}


static var _scripts: PackedStringArray = []


static func game_scripts() -> PackedStringArray:
	if not _scripts.is_empty():
		return _scripts
	var todo: Array[String] = ["res://"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for sub: String in da.get_directories():
			var p := dir.path_join(sub)
			if sub.begins_with(".") or p in ["res://addons", "res://tests", "res://tools"] or p.begins_with("res://systems/opus") or p.begins_with("res://systems/claude2") or p.begins_with("res://systems/fable"):
				continue
			todo.append(p)
		for f: String in da.get_files():
			if f.ends_with(".gd"):
				_scripts.append(dir.path_join(f))
	return _scripts


static func _size(v: Variant) -> int:
	match typeof(v):
		TYPE_ARRAY, TYPE_DICTIONARY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, \
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, \
		TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR4_ARRAY:
			return v.size()
	return 0


## Element count of every non-empty container in a static var of a loaded game script and in a
## member of an autoload: "file.gd::var" / "Autoload.var" -> elements.
static func containers(t: SceneTree) -> Dictionary:
	var out: Dictionary = {}
	for path: String in game_scripts():
		if not ResourceLoader.has_cached(path):
			continue
		var sc: Script = load(path) as Script
		if sc == null:
			continue
		for p: Dictionary in sc.get_script_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var v: Variant = sc.get(p["name"])
			var n := _size(v)
			if n > 0:
				out["%s::%s" % [path.get_file(), p["name"]]] = n
	for n: Node in t.root.get_children():
		if not _is_autoload(n):
			continue
		for p: Dictionary in n.get_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var k := _size(n.get(p["name"]))
			if k > 0:
				out["%s.%s" % [n.name, p["name"]]] = k
	return out


static func sample(t: SceneTree, label: String, opts: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"label": label, "msec": Time.get_ticks_msec()}
	for k: String in MON:
		d[k] = int(Performance.get_monitor(MON[k]))
	d["rss"] = rss_bytes()
	var tr := tree(t.root, PackedStringArray(opts.get("skip", [])))
	d["tree_total"] = tr["total"]
	d["by_class"] = tr["by_class"]
	d["by_anchor"] = tr["by_anchor"]
	d["skipped"] = tr["skipped"]
	d["nodes_outside_skip"] = int(tr["total"]) - _sum(tr["skipped"])
	d["tweens"] = t.get_processed_tweens().size()
	var timers := 0
	for n: Node in t.root.find_children("*", "Timer", true, false):
		timers += 1
	d["timers"] = timers
	d["audio"] = audio(t)
	var li := listeners(t, bool(opts.get("deep", false)))
	d["listeners_total"] = li["total"]
	d["listeners"] = li["detail"]
	d["dup_listeners"] = li["dups"]
	d["scene_dups"] = li["scene_dups"]
	if bool(opts.get("containers", true)):
		d["containers"] = containers(t)
	return d


static func _sum(h: Dictionary) -> int:
	var s := 0
	for k: Variant in h:
		s += int(h[k])
	return s


# --- series arithmetic (C312 / C315) ------------------------------------------------------------

## Least-squares slope of ys over 0..n-1 and the largest residual.
static func fit(ys: Array) -> Dictionary:
	var n := ys.size()
	if n < 2:
		return {"slope": 0.0, "resid": 0.0, "n": n}
	var mx := (n - 1) / 2.0
	var my := 0.0
	for y: Variant in ys:
		my += float(y)
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	for i: int in n:
		sxy += (i - mx) * (float(ys[i]) - my)
		sxx += (i - mx) * (i - mx)
	var slope := sxy / sxx
	var r := 0.0
	for i: int in n:
		r = maxf(r, absf(float(ys[i]) - (my + slope * (i - mx))))
	return {"slope": slope, "resid": r, "n": n}


## One series of per-loop values (identical loops), told apart against an absolute noise bound
## `noise` (the largest step a control series of the same quantity showed):
##   flat       every value within `noise` of the first
##   saturating rose, then the last `tail` values sit within `noise` of each other (a cache filled)
##   linear     every one of the last `tail` steps rose by more than `noise` (a leak's signature)
##   noisy      anything else (no verdict at this n)
static func classify(ys: Array, noise: float, tail: int = 3) -> String:
	var n := ys.size()
	if n < tail + 2:
		return "short"
	var lo := float(ys[0])
	var hi := float(ys[0])
	for y: Variant in ys:
		lo = minf(lo, float(y))
		hi = maxf(hi, float(y))
	if hi - lo <= noise:
		return "flat"
	var rising := true
	for i: int in range(n - tail, n):
		if float(ys[i]) - float(ys[i - 1]) <= noise:
			rising = false
	if rising:
		return "linear"
	var tlo := float(ys[n - tail])
	var thi := tlo
	for i: int in range(n - tail, n):
		tlo = minf(tlo, float(ys[i]))
		thi = maxf(thi, float(ys[i]))
	if thi - tlo <= noise and float(ys[n - 1]) > float(ys[0]):
		return "saturating"
	return "noisy"


## Keys of a per-sample histogram field and their class over the series (non-flat ones only).
static func classify_hist(series: Array, field: String, noise: float, tail: int = 3) -> Dictionary:
	var keys: Dictionary = {}
	for s: Dictionary in series:
		for k: Variant in (s.get(field, {}) as Dictionary):
			keys[k] = true
	var out: Dictionary = {}
	for k: Variant in keys:
		var ys: Array = series.map(func(s: Dictionary) -> int: return int((s.get(field, {}) as Dictionary).get(k, 0)))
		var c := classify(ys, noise, tail)
		if c != "flat":
			out[str(k)] = [c, ys]
	return out


static func hist_delta(a: Dictionary, b: Dictionary, cap: int = 30) -> Array:
	var keys: Dictionary = {}
	for k: Variant in a:
		keys[k] = true
	for k: Variant in b:
		keys[k] = true
	var rows: Array = []
	for k: Variant in keys:
		var dd := int(b.get(k, 0)) - int(a.get(k, 0))
		if dd != 0:
			rows.append([str(k), dd])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return absi(int(x[1])) > absi(int(y[1])))
	return rows.slice(0, cap)


# --- C312: cache or leak, entry by entry --------------------------------------------------------

## An int key or value that names an object id the engine no longer has. Object ids in Godot 4 carry
## a validator in the high bits, so small ints (counts, cell ids, seeds) are never read as ids.
static func _dead_id(v: Variant) -> bool:
	if typeof(v) != TYPE_INT:
		return false
	var i: int = v
	if i < (1 << 32):
		return false
	return not is_instance_id_valid(i)


## For every Dictionary / Array held in a static var of a loaded game script or an autoload member:
## [entries, entries whose key or value is a freed object (or a dead object id), RefCounted values
## that nothing but this container holds]. An entry of the second kind can never be hit or used
## again: a leaked reference. The third kind is what a cache holds by design (it may still be hit:
## a key built from data, not from an object, is read the same way next time). Whether those still
## grow over identical loops decides cache (saturates) or leak (grows with every loop).
static func cache_audit(t: SceneTree) -> Dictionary:
	var out: Dictionary = {}
	var holders: Array = []
	for path: String in game_scripts():
		if not ResourceLoader.has_cached(path):
			continue
		var sc: Script = load(path) as Script
		if sc == null:
			continue
		for p: Dictionary in sc.get_script_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				holders.append(["%s::%s" % [path.get_file(), p["name"]], sc, p["name"]])
	for n: Node in t.root.get_children():
		if not _is_autoload(n):
			continue
		for p: Dictionary in n.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				holders.append(["%s.%s" % [n.name, p["name"]], n, p["name"]])
	for h: Array in holders:
		var r := audit_value((h[1] as Object).get(h[2]))
		if not r.is_empty():
			out[h[0]] = r
	return out


## [entries, dead, only-here] for one Dictionary or Array (empty result for anything else or empty).
## "Only here": a RefCounted value whose reference count, read through the same code path, equals
## that of a probe value nothing else holds (calibrated once per container kind, so the reading
## variables' own references never have to be guessed).
static func audit_value(v: Variant) -> Array:
	var entries := 0
	var dead := 0
	var only := 0
	if not (v is Dictionary or v is Array):
		return []
	var lone: int = _lone_rc(v is Dictionary)
	for e: Array in _entries(v):
		entries += 1
		if _gone(e[0]) or _gone(e[1]):
			dead += 1
		elif int(e[2]) >= 0 and int(e[2]) <= lone:
			only += 1
	if entries == 0:
		return []
	return [entries, dead, only]


## [key (null for arrays), value, value's reference count or -1] for each entry.
static func _entries(v: Variant) -> Array:
	var out: Array = []
	if v is Dictionary:
		var d: Dictionary = v
		for k: Variant in d:
			out.append([k, null, _rc(d[k])])
			out[-1][1] = d[k]
	else:
		for val: Variant in (v as Array):
			out.append([null, val, _rc(val)])
	return out


static func _rc(v: Variant) -> int:
	if typeof(v) != TYPE_OBJECT or not is_instance_valid(v) or not (v is RefCounted):
		return -1
	return (v as RefCounted).get_reference_count()


static var _lone: Dictionary = {}


static func _lone_rc(dict: bool) -> int:
	if not _lone.has(dict):
		var probe: Variant = {"p": RefCounted.new()} if dict else [RefCounted.new()]
		_lone[dict] = int(_entries(probe)[0][2])
	return int(_lone[dict])


static func _gone(v: Variant) -> bool:
	if typeof(v) == TYPE_OBJECT:
		return not is_instance_valid(v)
	if typeof(v) == TYPE_CALLABLE:
		var cb: Callable = v
		return cb.get_object() == null and cb.get_object_id() != 0
	if typeof(v) == TYPE_ARRAY:
		# a binding like Settings._text_binds: [callable, callable] whose target is gone
		for e: Variant in (v as Array):
			if typeof(e) == TYPE_CALLABLE and not (e as Callable).is_valid():
				return true
		return false
	return _dead_id(v)

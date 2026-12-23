extends OchreFunPart
## Ochre's odd finds: 24 small things from the old mine that turn up when Lumi clears trash. This is the
## CONTENT: the rows (data/planets/ochre/odd_finds.json), the models (.._props.gd), what eight of them do
## (.._acts.gd) and the few rules the jokes depend on. The system that hides them in the trash is shared
## by all planets; until it uses these, nothing here shows up in the game by itself.
##   rows(), model(id), act(id, node), may_turn_up(row, found, share, site, on_road), reaction(row, found)
## Look at them: tools/ochre_fun_bench.gd, --bench-what=1..4 (six each) | acts | mid | done | [done,]id,id,..
## In the game: --ochre-fun=finds sets six of them down in front of Lumi (finds:quick: all at once).

const FILE: String = "res://data/planets/ochre/odd_finds.json"
const Props: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_finds_props.gd")
const Acts: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_finds_acts.gd")
const DEMO: Array[String] = ["zero_days", "egg_box", "teeth", "tape_roll", "card_house", "mug_mine"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Economy.read_json(FILE)
	return _data


static func rows() -> Array:
	return data()["finds"]


static func row(find_id: String) -> Dictionary:
	for r: Dictionary in rows():
		if r["id"] == find_id:
			return r
	return {}


static func model(find_id: String) -> Node3D:
	return Props.model(find_id)


static func act(find_id: String, node: Node3D) -> Tween:
	return Acts.act(find_id, node)


## `found`: the ids found so far. `share`: how much of Ochre is clean, 0 to 1. `site`: the base Lumi is
## at, -1 out in the land.
static func may_turn_up(r: Dictionary, found: Array, share: float, site: int, on_road: bool) -> bool:
	if found.has(r["id"]) or share < float(r["min_share"]):
		return false
	if r.has("after") and not found.has(r["after"]):
		return false
	var where: Variant = r["where"]
	if where is String:
		return where == "any" or on_road
	return int(where) == site


## What follows the line, with `found` holding this one too: {"done": ..} when it closes its series, else
## {"lumi": ..} or {"juno": ..}, or {}. English, for tr() where it is shown.
static func reaction(r: Dictionary, found: Array) -> Dictionary:
	if r.has("series") and rows().all(func(o: Dictionary) -> bool: return o.get("series") != r["series"] or found.has(o["id"])):
		for s: Dictionary in data()["series"]:
			if s["id"] == r["series"]:
				return {"done": s["done"]}
	for who: String in ["lumi", "juno"]:
		if r.has(who):
			return {who: r[who]}
	return {}


# --- To look at them ----------------------------------------------------------------------------------

static func bench(what: String) -> Array[Node3D]:
	var ids: Array = rows().map(func(r: Dictionary) -> String: return r["id"])
	var step: float = -1.0
	if what.is_valid_int():
		ids = ids.slice((what.to_int() - 1) * 6, what.to_int() * 6)
	elif what in ["acts", "mid", "done"]:
		ids = ids.filter(func(i: String) -> bool: return row(i).has("act"))
		step = {"acts": -1.0, "mid": 1.0, "done": 60.0}[what]
	elif what != "all":
		ids = Array(what.trim_prefix("done,").split(","))
		step = 60.0 if what.begins_with("done,") else -1.0
	var out: Array[Node3D] = []
	for i: String in ids:
		var n: Node3D = model(i)
		if step > 0.0 and row(i).has("act"):
			n.ready.connect(func() -> void: act(i, n).custom_step(step))
		out.append(n)
	return out


## `what` "quick": all six at once and three pictures, for a slow machine.
func demo(p: Node, what: String) -> void:
	var lumi: Node3D = p.get("lumi") as Node3D
	var up: Vector3 = lumi.global_position.normalized()
	var front: Vector3 = (-lumi.global_basis.z).slide(up).normalized()
	var side: Vector3 = front.cross(up).normalized()
	var mid: Vector3 = lumi.global_position + front * 5.0
	var nodes: Array[Node3D] = []
	for i: int in DEMO.size():
		@warning_ignore("integer_division")
		var at: Vector3 = mid + side * ((i % 3 - 1) * 2.4) + front * (i / 3 * 2.6)
		nodes.append(put(model(DEMO[i]), ground_xf(at.normalized(), -front)))
	var eye: Vector3 = lumi.global_position + up * 2.6 - front * 0.5
	await p.call("wait", 0.5)
	await p.call("picture", eye, mid + front * 1.2)
	if what == "quick":
		for i: int in DEMO.size():
			act(DEMO[i], nodes[i])
		tell(tr(str(row("teeth")["line"])))
		await p.call("wait", 6.0)
		await p.call("picture", eye, mid + front * 1.2)
		await p.call("picture")
		clear()
		return
	var found: Array = []
	for i: int in DEMO.size():
		var r: Dictionary = row(DEMO[i])
		found.append(DEMO[i])
		tell(tr(str(r["line"])))
		var t: Tween = act(DEMO[i], nodes[i])
		p.call("check", "%s %s" % [DEMO[i], "does something" if t != null else "just stands there"], (t != null) == r.has("act"))
		await p.call("wait", 1.9)
		var at_i: Vector3 = nodes[i].global_position
		await p.call("picture", at_i - front * 2.4 + up * 1.5 + side * 0.5, at_i + up * 0.4)
		await p.call("wait", 3.0)
		var say_it: Dictionary = reaction(r, found)
		for who: String in say_it:
			if who != "done":
				chat([{who: tr(str(say_it[who]))}])
		p.call("check", "%s has come to rest" % DEMO[i], t == null or not t.is_running())
	await p.call("picture", eye, mid + front * 1.2)
	clear()

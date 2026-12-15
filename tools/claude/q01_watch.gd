extends Node
## [claude Q01] Watches an unstaged first hour (issue #98 Q01, docs/qa/claude/q01.md). Added under
## the root by tools/claude/q01_probe.gd; changes nothing in the game. Game time throughout is
## GameState.stats.time_played (seconds).
## Records:
##   firsts    first junk piece scooped (the manual pickup), first bale pressed, first sale at the
##             scale, first upgrade, first robot of each type, first sale by the crew (a Haul Bug's
##             SphereCrew.cash), first crew bale sold at the scale by anyone (Lumi carrying it, a belt)
##   events    every upgrade / build / robot / research / goal card change / toast, with its time
##   samples   every SAMPLE_S: purse, card, chest fill, Lumi's speed and position, scoops and sales
##             since the last sample, robots, crew bales waiting, and what the workbench offers:
##             rows the player could buy right now ("ready") and rows he can see but not pay ("short")
## Output: [q01] lines and a JSON report at --q01-out=PATH (written every minute and at exit).

const SAMPLE_S: float = 10.0
const POLL_S: float = 0.1

var world: Node
var _out: String = ""
var _firsts: Dictionary = {}
var _events: Array = []
var _samples: Array = []
var _t_poll: float = 0.0
var _t_sample: float = -999.0
var _t_write: float = 0.0
var _card_key: String = ""
var _card_since: float = 0.0
var _cards: Array = []  # [key, text, start_s, dur_s, price]
var _scoops: int = 0
var _scoops_at_sample: int = 0
var _sales: Array = []  # [t, value, source]
var _sales_at_sample: int = 0
var _crew_sales: int = 0
var _lumi_infos: Array = []  # cube_made info dicts (Lumi's own bales)
var _claimed_seen: Dictionary = {}  # cube instance id -> source, claimed by the scale
var _cash_queue: Array = []  # sources of claimed cubes, in the order the scale takes them
var _crew_hooked: Object = null
var _last_pos := Vector3.ZERO
var _dist_since_sample: float = 0.0
var _started: bool = false
var _start_wall: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out = DevHooks.get_s("q01-out", "")
	_start_wall = Time.get_ticks_msec()
	EventBus.junk_scooped.connect(func(tid: String, _p: Vector3) -> void:
		_scoops += 1
		_first("pickup", {"type": tid}))
	EventBus.cube_made.connect(func(info: Dictionary) -> void:
		_lumi_infos.append(info)
		if _lumi_infos.size() > 200:
			_lumi_infos.pop_front()
		_first("bale_made"))
	EventBus.cube_cashed.connect(_on_cashed)
	EventBus.upgrade_bought.connect(func(id: String, lv: int) -> void:
		_first("upgrade", {"id": id})
		_ev("upgrade", {"id": id, "level": lv, "cubes_after": _cubes()}))
	EventBus.robot_built.connect(func(n: String) -> void:
		var tid: String = _robot_type(n)
		_first("robot", {"type": tid})
		_first("robot_" + tid)
		_ev("robot", {"name": n, "type": tid, "cubes_after": _cubes()}))
	EventBus.research_completed.connect(func(id: String) -> void: _ev("research_done", {"id": id}))
	EventBus.hex_cleaned.connect(func(h: int, _p: Vector3, b: BigNum) -> void:
		_first("hex")
		_ev("hex", {"hex": h, "bonus": snappedf(b.to_float(), 1.0)}))
	EventBus.milestone_reached.connect(func(id: String) -> void: _ev("milestone", {"id": id}))
	EventBus.toast.connect(func(text: String, kind: String) -> void: _ev("toast", {"text": text.left(90), "kind": kind}))
	EventBus.currency_changed.connect(_on_currency)
	EventBus.part_found.connect(func(_t: int, _r: int) -> void: _first("part"))
	print("[q01] watch on, out=%s" % _out)


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _cubes() -> float:
	return snappedf(GameState.get_currency("cubes").to_float(), 1.0)


func _first(key: String, data: Dictionary = {}) -> void:
	if _firsts.has(key):
		return
	var d: Dictionary = {"t_s": snappedf(_now(), 0.1), "t_min": snappedf(_now() / 60.0, 0.01)}
	d.merge(data)
	_firsts[key] = d
	print("[q01] FIRST %-14s %6.2f min %s" % [key, _now() / 60.0, JSON.stringify(data)])


func _ev(kind: String, data: Dictionary) -> void:
	var e: Dictionary = {"t_s": snappedf(_now(), 0.1), "kind": kind}
	e.merge(data)
	_events.append(e)
	if kind != "toast" and kind != "hex":
		print("[q01] %6.2f min %s %s" % [_now() / 60.0, kind, JSON.stringify(data)])


func _robot_type(n: String) -> String:
	if world == null or world.get("fleet") == null:
		return "?"
	var r: Variant = world.fleet.find_robot(n)
	if r != null and r is Robot:
		return (r as Robot).type_id
	if world.fleet is SphereFleet:
		for u: Dictionary in (world.fleet as SphereFleet).crew.robots():
			if str(u["name"]) == n:
				return str(u["type"])
	return "?"


func _on_cashed(v: BigNum, _p: Vector3) -> void:
	var src: String = str(_cash_queue.pop_front()) if not _cash_queue.is_empty() else "unknown"
	_sales.append([snappedf(_now(), 0.1), snappedf(v.to_float(), 0.1), src])
	_first("sale", {"value": snappedf(v.to_float(), 0.1), "source": src})
	_first("sale_" + src, {"value": snappedf(v.to_float(), 0.1)})


var _prev_cubes: float = 0.0
var _dumps_seen: int = 0
var _last_rise: float = 0.0
var _income_total: float = 0.0  # every rise of the purse
var _spent_total: float = 0.0   # every fall


## Every rise of the purse. Before the Baler the bin pays for a loose chest (core/pace.gd
## try_dump, stat junk_dumps): the first "sale" a player meets.
func _on_currency(cur: String, amount: BigNum) -> void:
	if cur != "cubes":
		return
	var a: float = amount.to_float()
	if a > _prev_cubes + 0.001:
		_first("income", {"amount": snappedf(a - _prev_cubes, 0.1)})
		_last_rise = a - _prev_cubes
		_income_total += a - _prev_cubes
	elif a < _prev_cubes - 0.001:
		_spent_total += _prev_cubes - a
	_prev_cubes = a


func _on_crew_cash(value: float) -> void:
	_crew_sales += 1
	_sales.append([snappedf(_now(), 0.1), snappedf(value, 0.1), "crew_haul"])
	_first("crew_sale", {"value": snappedf(value, 0.1)})


## Sources of the bales the scale takes: Lumi's own (cube_made info), a crew bale (SphereBales'
## cubes) or other (a belt's / auto-baler's bale).
func _watch_claims() -> void:
	var crew_ids: Dictionary = {}
	var crew: SphereCrew = _crew()
	if crew != null and crew.bale_view != null:
		for c: Variant in crew.bale_view.get("_cubes").values():
			if c is Node and is_instance_valid(c):
				crew_ids[(c as Node).get_instance_id()] = true
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n as JunkCube
		if c == null:
			continue
		var id: int = c.get_instance_id()
		if crew_ids.has(id):
			c.set_meta("q01_src", "crew_bale")
		if not c.claimed or _claimed_seen.has(id):
			continue
		var src: String = str(c.get_meta("q01_src", ""))
		if src == "":
			src = "other"
			for inf: Variant in _lumi_infos:
				if is_same(inf, c.info):
					src = "lumi"
					break
		_claimed_seen[id] = src
		_cash_queue.append(src)
	if _claimed_seen.size() > 4000:
		_claimed_seen.clear()


func _crew() -> SphereCrew:
	if world == null or not is_instance_valid(world) or world.get("fleet") == null:
		return null
	if world.fleet is SphereFleet:
		return (world.fleet as SphereFleet).crew
	return null


func _find_world() -> void:
	for n: Node in get_tree().root.find_children("*", "SliceOrbit", true, false):
		var so: SliceOrbit = n as SliceOrbit
		if so and so.w != null and not bool(so.w.get("building")):
			world = so.w
			return


func _process(delta: float) -> void:
	_t_poll += delta
	if _t_poll < POLL_S:
		return
	_t_poll = 0.0
	if world == null or not is_instance_valid(world):
		world = null
		_find_world()
		if world == null:
			return
		if not _started:
			_started = true
			print("[q01] world ready at %.1f s game, %.0f s wall" % [_now(), (Time.get_ticks_msec() - _start_wall) / 1000.0])
	var crew: SphereCrew = _crew()
	if crew != null and _crew_hooked != crew:
		crew.bale_cashed.connect(_on_crew_cash)
		_crew_hooked = crew
	_watch_claims()
	var d: int = int(GameState.stats.get("junk_dumps", 0))  # inc_stat comes just after the pay
	if d > _dumps_seen:
		_dumps_seen = d
		_first("bin_dump", {"paid": snappedf(_last_rise, 0.1)})
		_sales.append([snappedf(_now(), 0.1), snappedf(_last_rise, 0.1), "bin_dump"])
	var p: Patch = world.get("patch") as Patch
	if p:
		var pos: Vector3 = p.global_position
		if _last_pos != Vector3.ZERO:
			_dist_since_sample += minf(pos.distance_to(_last_pos), 20.0)
		_last_pos = pos
	_watch_card()
	_watch_wren()
	if _now() - _t_sample >= SAMPLE_S:
		_sample()
	if _now() - _t_write >= 60.0:
		_t_write = _now()
		_write()


var _wren_wait_since: float = -1.0
var _wren_said: float = -999.0


## WREN's queue (story/wren.gd): a line waits while a modal is open or the message bar still holds
## one of hers. Logs what holds it when a line has waited over 30 game s (every 30 s after that).
func _watch_wren() -> void:
	var wr: Node = world.get("wren") as Node
	if wr == null:
		return
	var q: Array = wr.get("_queue")
	if q.is_empty():
		_wren_wait_since = -1.0
		return
	if _wren_wait_since < 0.0:
		_wren_wait_since = _now()
		return
	if _now() - _wren_wait_since < 30.0 or _now() - _wren_said < 30.0:
		return
	_wren_said = _now()
	var modal: bool = world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	var opened: Array = []
	for k: String in ["pause_menu", "upgrades", "codex", "doc_view"]:
		var m: Node = world.get(k)
		if m != null and bool(m.get("is_open")):
			opened.append(k)
	for b: Node in get_tree().get_nodes_in_group("bot_bay"):
		if b is BotBay and (b as BotBay).is_open():
			opened.append("bot_bay")
	var sub: Subtitles = Subtitles.current
	var bar: String = "none"
	if sub != null and is_instance_valid(sub):
		var cur: Dictionary = sub.get("_cur")
		var sq: Array = sub.get("_queue")
		bar = "busy_wren=%s phase=%d cur=%s/%s queue=%s" % [str(sub.is_busy("wren")), int(sub.get("_phase")), str(cur.get("speaker", "")),
			str(cur.get("text", "")).left(50), str(sq.map(func(x: Dictionary) -> String: return "%s:%s" % [str(x.get("speaker", "")), str(x.get("prio", ""))]))]
	var line: String = "[q01] %6.2f min WREN-WAIT %.0f s, %d queued (\"%s\"), cooldown %.1f, modal=%s %s, bar: %s" % [_now() / 60.0,
		_now() - _wren_wait_since, q.size(), str((q[0] as Dictionary).get("text", "")).left(60), float(wr.get("_cooldown")), str(modal), str(opened), bar]
	print(line)
	_ev("wren_wait", {"line": line})


func _card_now() -> Dictionary:
	var ob: Objectives = world.get("objectives") as Objectives
	return ob.current() if ob else {}


func _watch_card() -> void:
	var d: Dictionary = _card_now()
	var key: String = str(d.get("id", ""))
	if key == "":
		key = str(d.get("key", ""))
	var text: String = str(d.get("text", ""))
	var k: String = key + "|" + text
	if k == _card_key:
		return
	if _card_key != "":
		(_cards[-1] as Array)[3] = snappedf(_now() - _card_since, 0.1)
	_card_key = k
	_card_since = _now()
	_cards.append([key, text, snappedf(_now(), 0.1), -1.0])
	print("[q01] %6.2f min CARD %s \"%s\" cubes=%.0f" % [_now() / 60.0, key, text, _cubes()])


## What the workbench would list right now: [ready ids, short ids], tab by tab as the bench opens them.
func _offers() -> Array:
	var ready: Array = []
	var short: Array = []
	var rows: Array = []
	if true:  # the bench screen's rows (the card says when the bench itself is still to be found)
		for r: Dictionary in BenchLists.upgrades(world):
			rows.append(["up:", r])
		for r: Dictionary in BenchLists.builds(world):
			rows.append(["build:", r])
		if BenchTiers.tab_open("research"):
			for r: Dictionary in BenchLists.research():
				if not bool(r.get("_busy_tag", false)):
					rows.append(["res:", r])
	if BenchTiers.tab_open("bots") and world.get("fleet") != null and BenchTiers.tier() >= BenchTiers.tier_for_tab("bots"):
		for r: Dictionary in BenchBots.rows(world.fleet, Callable()):
			rows.append(["bot:", r])
	for pr: Array in rows:
		var r: Dictionary = pr[1]
		var st: String = str(r.get("state", ""))
		var id: String = str(pr[0]) + str(r.get("id", "?"))
		if st == "ready" and str(r.get("action", "x")) != "":
			ready.append(id)
		elif st == "short":
			short.append(id)
	return [ready, short]


func _sample() -> void:
	_t_sample = _now()
	var p: Patch = world.get("patch") as Patch
	var crew: SphereCrew = _crew()
	var off: Array = _offers()
	var fill: float = -1.0
	if p:
		fill = snappedf(p.compartment.fill, 0.1)
	var s: Dictionary = {"t_s": snappedf(_now(), 0.1), "cubes": _cubes(), "parts": snappedf(GameState.get_currency("parts").to_float(), 1.0),
		"card": _card_key, "fill": fill, "carried": p.carried.size() if p else -1,
		"moved_m": snappedf(_dist_since_sample, 0.1), "scoops": _scoops - _scoops_at_sample, "sales": _sales.size() - _sales_at_sample,
		"robots": int(world.fleet.robot_total()) if world.get("fleet") != null else 0,
		"crew_bales": crew.bales.size() if crew else 0, "hexes": int(world.field.cleaned_count) if world.get("field") else 0,
		"income_total": snappedf(_income_total, 1.0), "earned_total": snappedf(BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float(), 1.0),
		"spent_total": snappedf(_spent_total, 1.0),
		"ready": off[0], "short": off[1], "upgrades_bought": int(GameState.stats.get("upgrades_bought", 0)),
		"pos": [snappedf(p.global_position.x, 0.1), snappedf(p.global_position.y, 0.1), snappedf(p.global_position.z, 0.1)] if p else []}
	_scoops_at_sample = _scoops
	_sales_at_sample = _sales.size()
	_dist_since_sample = 0.0
	_samples.append(s)
	print("[q01] S %6.2f min cubes=%.0f parts=%.0f fill=%s moved=%.0f scoops=%d sales=%d robots=%d crewbales=%d ready=%s" % [_now() / 60.0,
		s["cubes"], s["parts"], str(fill), s["moved_m"], s["scoops"], s["sales"], s["robots"], s["crew_bales"], ",".join(off[0])])


func _write() -> void:
	if _out == "":
		return
	var rep: Dictionary = {"firsts": _firsts, "events": _events, "samples": _samples, "cards": _cards, "sales": _sales,
		"crew_sales": _crew_sales, "now_s": snappedf(_now(), 0.1), "card_now_since_s": snappedf(_card_since, 0.1),
		"args": OS.get_cmdline_user_args()}
	var path: String = _out if _out.begins_with("/") else ProjectSettings.globalize_path("res://" + _out)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(rep))


func _exit_tree() -> void:
	_write()
	print("[q01] report written at %.2f min" % (_now() / 60.0))

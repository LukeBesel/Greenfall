extends Node
## [C278] Unprompted downtime before West Bank after early spending (Claude 2, block C276-C280).
##
## Player: O022's card-only novice (tools/claude2/c276/card_only_bot.gd, copied from
## opus/O022-6762a034): the shipped autoplay walking/scooping/selling, buying only what the card names.
## Early spending (O172's policy, opus/O172-6762a034): until the Bot Bay stands, every Parts yard build
## the workbench offers is bought through the real YardBuilds.build the moment it is buyable.
##   --c278-spend=none|parts|all   all = parts + every affordable cube upgrade row once (Lumi upgrades)
## Watched every 0.25 s of play time, until the card "Clean the west bank" (wend_approach) is done or
## --c278-minutes. A "prompt" is anything new the player is told: the card id, its title or why line,
## the situation line, a bar (subtitle) line, a toast, or a floating text. Downtime = play time between
## two prompts. Also tracks "card silence": time the card stays on one id with nothing new said.
## Output: [c278] lines and --c278-out=/abs.json.

var done := false
var spend := "none"
var minutes := 70.0
var out_path := ""
var w: Node
var ob: Objectives
var _t_last := 0.0
var _gaps: Array = []
var _events: Array = []
var _cards: Array = []
var _seen := {}
var _last := {}
var _spent: Array = []
var _next_poll := 0.0
var _marks := {}
var _toasts: Array = []
var _t_last_i := 0.0  # instructions only (card, situation, bar, hint/story/goal toasts)
var _igaps: Array = []
var _wend_seen := false


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	spend = _arg("c278-spend", "none")
	minutes = float(_arg("c278-minutes", "70"))
	out_path = _arg("c278-out", "/tmp/c278.json")
	w = get_tree().current_scene
	ob = w.get("objectives") as Objectives
	var nb: AutoplayBot = (load("res://tools/claude2/c276/card_only_bot.gd") as Script).new(w)
	nb.world_space = true
	(w.get("patch") as Patch).input = nb
	w.set("bot", nb)
	EventBus.toast.connect(func(t: String, k: String) -> void: _toasts.append([t, k]))
	EventBus.robot_built.connect(func(n: String) -> void: _ev("robot", n))
	EventBus.upgrade_bought.connect(func(id: String, lv: int) -> void: _ev("upgrade", "%s %d" % [id, lv]))
	_t_last = _now()
	_t_last_i = _now()
	print("[c278] spend %s, cap %.0f min, t0 %.1f" % [spend, minutes, _now()])


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _ev(kind: String, what: String) -> void:
	_events.append({"t": snappedf(_now(), 0.1), "kind": kind, "what": what})


func _prompt(src: String, text: String, instr := true) -> void:
	var t := _now()
	if instr:
		var gi := t - _t_last_i
		if gi >= 1.0:
			_igaps.append({"from": snappedf(_t_last_i, 0.1), "s": snappedf(gi, 0.1), "card": str(ob.current().get("id", "")), "ended_by": src, "text": text.left(90)})
		_t_last_i = t
	var g := t - _t_last
	if g >= 1.0:
		_gaps.append({"from": snappedf(_t_last, 0.1), "s": snappedf(g, 0.1), "card": str(ob.current().get("id", "")), "ended_by": src, "text": text.left(90)})
	_t_last = t


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _spend_now() -> void:
	if BenchTiers.tier() >= 2:
		return
	var lvl := int(GameState.world.get("hub_level", 1))
	var again := true
	while again:
		again = false
		var ids: Array = []
		for id: String in (YardBuilds.cfg().get("builds", {}) as Dictionary).keys():
			var cost: Dictionary = YardBuilds.def(id).get("cost", {})
			if float(cost.get("parts", 0.0)) > 0.0 and not YardBuilds.built(id) and YardBuilds.block_reason(id, lvl) == "":
				ids.append(id)
		ids.sort_custom(func(a: String, b: String) -> bool: return float(YardBuilds.def(a).cost.parts) < float(YardBuilds.def(b).cost.parts))
		for id: String in ids:
			if YardBuilds.build(id, lvl):
				_spent.append({"t": snappedf(_now(), 0.1), "what": id})
				_ev("spend", id)
				again = true
				break
	if spend == "all":
		for r: Dictionary in BenchLists.upgrades(w):
			var id := str(r.get("id", ""))
			if str(r.get("state", "")) == "ready" and Economy.upgrade_defs.has(id) and GameState.level_of(id) == 0:
				if GameState.can_afford("cubes", Economy.upgrade_cost(id)):
					Economy.buy_upgrade(id, 1)
					_spent.append({"t": snappedf(_now(), 0.1), "what": "up:" + id})


func _process(_d: float) -> void:
	if done or w == null or not is_instance_valid(w):
		return
	var t := _now()
	if spend != "none":
		_spend_now()
	if t < _next_poll:
		return
	_next_poll = t + 0.25
	var def := ob.current()
	var cid := str(def.get("id", ""))
	var tx: Array = Objectives.texts(def) if not def.is_empty() else ["", ""]
	var bar := Subtitles.current.current_text() if is_instance_valid(Subtitles.current) else ""
	var src := {"card": cid, "title": str(tx[0]), "why": str(tx[1]), "situation": ob.situation, "bar": bar}
	for k: String in src:
		var v := str(src[k]).strip_edges()
		if v == "" or str(_last.get(k, "")) == v:
			_last[k] = v
			continue
		_last[k] = v
		_prompt(k, v)
		if not _seen.has(k + "|" + v):
			_seen[k + "|" + v] = snappedf(t, 0.1)
	if cid != str(_marks.get("_card", "")):
		_cards.append({"t": snappedf(t, 0.1), "id": cid, "title": str(tx[0])})
		_marks["_card"] = cid
		print("[c278] t=%.1f min card %s '%s' cubes %d parts %d" % [t / 60.0, cid, tx[0], int(GameState.get_currency("cubes").to_float()), int(_parts())])
	for x: Array in _toasts:
		_prompt("toast:" + str(x[1]), str(x[0]), str(x[1]) in ["hint", "story", "goal"])
	_toasts.clear()
	if cid == "wend_approach" and not _wend_seen:
		_wend_seen = true
		_marks["wend_at"] = snappedf(t, 0.1)
	if _wend_seen and cid != "wend_approach" and not _marks.has("wend_done"):
		_marks["wend_done"] = snappedf(t, 0.1)
	if t >= minutes * 60.0 or _marks.has("wend_done"):
		_finish()


func _summ(lo: float, hi: float, src: Array = []) -> Dictionary:
	if src.is_empty():
		src = _gaps
	var gs: Array = []
	for g: Dictionary in src:
		if float(g.from) >= lo and float(g.from) < hi:
			gs.append(g)
	var tail := hi - _t_last if _t_last < hi and _t_last >= lo else 0.0
	gs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.s) > float(b.s))
	var over60 := 0.0
	var n60 := 0
	for g: Dictionary in gs:
		if float(g.s) >= 60.0:
			over60 += float(g.s)
			n60 += 1
	return {"span_s": snappedf(hi - lo, 0.1), "gaps_ge1s": gs.size(), "longest": gs.slice(0, 5), "sum_ge60_s": snappedf(over60, 0.1), "n_ge60": n60, "open_tail_s": snappedf(tail, 0.1)}


## Card silence: for each card, the longest stretch on it with no prompt at all.
func _card_silence(src: Array) -> Array:
	var out: Array = []
	for i: int in _cards.size():
		var c: Dictionary = _cards[i]
		var t1 := float(_cards[i + 1].t) if i + 1 < _cards.size() else _now()
		var best := 0.0
		for g: Dictionary in src:
			if float(g.from) >= float(c.t) and float(g.from) < t1:
				best = maxf(best, float(g.s))
		out.append({"id": c.id, "at_min": snappedf(float(c.t) / 60.0, 0.01), "on_s": snappedf(t1 - float(c.t), 0.1), "longest_silence_s": snappedf(best, 0.1)})
	return out


func _finish() -> void:
	done = true
	_prompt("end", "end")
	var wend := float(_marks.get("wend_at", _now()))
	var res := {"spend": spend, "spent": _spent, "marks": _marks, "end_min": snappedf(_now() / 60.0, 0.01),
		"before_wend": _summ(0.0, wend), "on_wend": _summ(wend, _now()) if _marks.has("wend_at") else {},
		"before_wend_instr": _summ(0.0, wend, _igaps), "on_wend_instr": _summ(wend, _now(), _igaps) if _marks.has("wend_at") else {},
		"cards": _card_silence(_gaps), "cards_instr": _card_silence(_igaps), "events": _events, "gaps": _gaps, "igaps": _igaps, "said_n": _seen.size()}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	print("[c278] RESULT spend=%s wend_at=%.2f min wend_done=%s before=%s instr=%s" % [spend, wend / 60.0, str(_marks.get("wend_done", "-")), JSON.stringify(res.before_wend), JSON.stringify(res.before_wend_instr)])
	get_tree().quit()

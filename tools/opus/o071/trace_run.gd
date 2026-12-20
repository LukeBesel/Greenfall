extends Node
## [O071] Samples the oracle (tools/opus/o071/oracle.gd) every 2 s of play during a real bot run,
## plus the broke counterfactual every 10 s. Writes one JSON line per sample that fails, one per
## card change, and a summary line; a "dead stretch" is consecutive failing samples on one card.

const Oracle := preload("res://tools/opus/o071/oracle.gd")

var done: bool = false
var mode: String = "optimizer"
var minutes: float = 120.0
var out_path: String = ""
var w: Node
var _f: FileAccess
var _next: float = 0.0
var _next_broke: float = 0.0
var _last_card: String = ""
var _n: int = 0
var _bad: int = 0
var _bad_broke: int = 0
var _why: Dictionary = {}
var _stretch_card: String = ""
var _stretch_t0: float = -1.0
var _stretch_why: String = ""
var _longest: Dictionary = {}


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	mode = _arg("o071-mode", "optimizer")
	minutes = float(_arg("o071-minutes", "120"))
	out_path = _arg("o071-out", "user://o071.jsonl")
	w = get_tree().current_scene
	_f = FileAccess.open(out_path, FileAccess.WRITE)
	if w == null:
		push_error("[o071] no world")
		done = true
		return
	if mode == "novice":
		var nb: AutoplayBot = (load("res://tools/opus/o071/novice_bot.gd") as Script).new(w)
		nb.world_space = true
		(w.get("patch") as Patch).input = nb
		w.set("bot", nb)
	print("[o071] mode %s, %.0f min" % [mode, minutes])


func _now() -> float:
	if mode == "audit":  # the beam audit stages states without play time: sample on the wall clock
		return Time.get_ticks_msec() / 1000.0
	return float(GameState.stats.get("time_played", 0.0))


func _line(d: Dictionary) -> void:
	_f.store_line(JSON.stringify(d))
	_f.flush()


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t: float = _now()
	if t < _next:
		return
	_next = t + (0.5 if mode == "audit" else 2.0)
	var r: Dictionary = Oracle.judge(w)
	r["t"] = snappedf(t, 0.1)
	_n += 1
	var card: String = str(r.get("card", ""))
	if card != _last_card:
		_line({"t": r.t, "ev": "card", "card": card, "text": r.get("text", ""), "planet": r.get("planet", "")})
		_last_card = card
	if not bool(r.ok):
		_bad += 1
		var key: String = str(r.why).split(":")[0].left(60)
		_why[key] = int(_why.get(key, 0)) + 1
		r["ev"] = "bad"
		_line(r)
		if _stretch_t0 < 0.0 or card != _stretch_card:
			_close_stretch(t)
			_stretch_t0 = t
			_stretch_card = card
			_stretch_why = str(r.why)
	else:
		_close_stretch(t)
	if t >= _next_broke:
		_next_broke = t + 10.0
		var b: Dictionary = Oracle.judge_broke(w)
		if not bool(b.ok):
			_bad_broke += 1
			b["t"] = snappedf(t, 0.1)
			b["ev"] = "bad_broke"
			_line(b)
	if t >= minutes * 60.0 or (mode == "audit" and _audit_over()):
		_finish()


var _t_start: float = -1.0


## The audit quits the game itself; stop a little before (its summary prints [beam-audit] ... done).
func _audit_over() -> bool:
	if _t_start < 0.0:
		_t_start = _now()
	return false


func _close_stretch(t: float) -> void:
	if _stretch_t0 < 0.0:
		return
	var len: float = t - _stretch_t0
	_line({"ev": "stretch", "card": _stretch_card, "t0": snappedf(_stretch_t0, 0.1), "len": snappedf(len, 0.1), "why": _stretch_why})
	if len > float(_longest.get("len", 0.0)):
		_longest = {"card": _stretch_card, "t0": snappedf(_stretch_t0, 0.1), "len": snappedf(len, 0.1), "why": _stretch_why}
	_stretch_t0 = -1.0


func _finish() -> void:
	_close_stretch(_now())
	done = true
	_line({"ev": "summary", "mode": mode, "samples": _n, "bad": _bad, "bad_broke": _bad_broke, "why": _why, "longest": _longest,
		"planet": PlanetSteps.planet(), "card": _last_card, "hexes": int(GameState.stats.get("hexes_cleaned", 0))})
	_f.close()
	print("[o071] done: %d samples, %d bad, %d bad when broke, longest %s" % [_n, _bad, _bad_broke, str(_longest)])
	get_tree().quit()

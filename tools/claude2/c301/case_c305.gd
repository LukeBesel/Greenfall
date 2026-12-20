extends RefCounted
## [C305] Shortest pad input sequence to an unrecoverable focus state.
## Seeded random pad walk from play at the (repaired) workbench, in episodes of EP presses over
## {D-pad x4, A, B, X, Y, LB, RB, Start}. After each press: a "lost" sample is a modal screen open
## (pause menu or bench) with no focus, a focus outside the top screen, hidden or queued for
## deletion. After each episode a recovery probe: one D-pad down must give a valid focus (or play),
## and at most 5 B presses must return to play with Lumi's input on. A probe failure is
## "unrecoverable"; its episode is replayed from play by shortest suffix to report the shortest
## sequence that reproduces it. Synthetic pad events only; no UI method is called.
## --c2-seed=N, --c2-budget-s=S (default 420), --c2-ep=N (default 10).

const BTNS: Array[int] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START]


static func _top(h: Node) -> Control:
	var w: Node = h.get("_w")
	var pm: Node = w.get("pause_menu")
	if pm != null and bool(pm.get("is_open")):
		return pm as Control
	var scr: UpgradesScreen = h.call("bench")
	if scr != null and scr.is_open:
		return scr
	return null


## "" when fine, else why the focus is lost.
static func _lost(h: Node) -> String:
	var top: Control = _top(h)
	if top == null:
		return ""
	var f: Control = h.call("focus")
	if f == null:
		return "no focus"
	if f.is_queued_for_deletion():
		return "focus on a freed control"
	if not f.is_visible_in_tree():
		return "focus on a hidden control %s" % h.call("fname", f)
	# Settings and other sub-panels can be siblings of the pause menu: only flag the bench.
	if top is UpgradesScreen and not top.is_ancestor_of(f):
		return "focus outside the bench %s" % h.call("fname", f)
	return ""


static func _press(h: Node, b: int) -> void:
	await h.call("button", b, "", 3, 3)
	await h.call("frames", 6)


static func _in_play(h: Node) -> bool:
	return _top(h) == null and str(h.call("screens")) == "play" and WalkOpening._input_on()


## Probe: "" when recoverable, else the failure.
static func _probe(h: Node) -> String:
	if _in_play(h):
		return ""
	await _press(h, JOY_BUTTON_DPAD_DOWN)
	await h.call("secs", 0.2)
	var after_dir: String = _lost(h)
	for i: int in 5:
		if _in_play(h):
			break
		await _press(h, JOY_BUTTON_B)
		await h.call("secs", 0.4)
	if not _in_play(h):
		return "B x5 does not return to play (screens %s, focus %s)" % [h.call("screens"), h.call("fname", h.call("focus"))]
	if after_dir != "":
		return "a D-pad press does not restore the focus (%s)" % after_dir
	return ""


static func _back_to_bench(h: Node) -> void:
	var w: Node = h.get("_w")
	if not bool(w.call("near_bench")):
		await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"), func() -> bool: return bool(w.call("near_bench")), "the bench")


## Plays `seq` from play at the bench; returns the first lost reason during it, or the probe failure.
static func _replay(h: Node, seq: Array) -> String:
	var first: String = ""
	for b: int in seq:
		await _press(h, b)
		var why: String = _lost(h)
		if why != "" and first == "":
			first = why
	var p: String = await _probe(h)
	return p if p != "" else ""


static func run(h: Node) -> void:
	var w: Node = h.get("_w")
	await WalkOpening._checklist()  # earned: bench repaired, 35 cubes
	await _back_to_bench(h)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(DevHooks.get_s("c2-seed", "305"))
	var budget_ms: int = int(DevHooks.get_s("c2-budget-s", "420")) * 1000
	var ep_len: int = int(DevHooks.get_s("c2-ep", "10"))
	var t0 := Time.get_ticks_msec()
	var presses := 0
	var episodes := 0
	var lost_samples: Dictionary = {}  # reason kind -> shortest prefix (from play)
	var failures: Array = []  # [reason, seq]
	while Time.get_ticks_msec() - t0 < budget_ms:
		await _back_to_bench(h)
		var seq: Array = []
		for i: int in ep_len:
			var b: int = BTNS[rng.randi_range(0, BTNS.size() - 1)]
			seq.append(b)
			await _press(h, b)
			presses += 1
			var why: String = _lost(h)
			if why != "":
				var kind: String = why.split(" (")[0].split(" @")[0]
				kind = kind.substr(0, kind.find(" ", 14)) if kind.length() > 40 else kind
				if not lost_samples.has(kind) or (lost_samples[kind] as Array).size() > seq.size():
					lost_samples[kind] = seq.duplicate()
					h.call("note", "lost focus after %d presses: %s via %s" % [seq.size(), why, _names(seq)])
		var p: String = await _probe(h)
		episodes += 1
		if p != "":
			h.call("note", "UNRECOVERABLE after %s: %s" % [_names(seq), p])
			failures.append([p, seq.duplicate()])
			if failures.size() >= 3:
				break
	h.call("note", "walk: %d episodes, %d presses, %.0f s, seed %s" % [episodes, presses, (Time.get_ticks_msec() - t0) / 1000.0, DevHooks.get_s("c2-seed", "305")])
	for k: String in lost_samples:
		h.call("note", "shortest prefix to transient '%s': %d presses %s" % [k, (lost_samples[k] as Array).size(), _names(lost_samples[k])])
	# Shortest suffix that still reproduces each unrecoverable state.
	for f: Array in failures:
		var seq: Array = f[1]
		var best: Array = seq
		for k: int in range(1, seq.size() + 1):
			await _back_to_bench(h)
			var sub: Array = seq.slice(seq.size() - k)
			var r: String = await _replay(h, sub)
			if r != "":
				best = sub
				break
		h.call("note", "shortest reproducing sequence (%d): %s -> %s" % [best.size(), _names(best), f[0]])
	h.call("check", failures.is_empty(), "C305: no unrecoverable focus state in %d random pad episodes (%s)" % [episodes, "none" if failures.is_empty() else str(failures.size())])
	await _back_to_bench(h)
	h.call("check", _in_play(h), "C305: play resumes at the end")


static func _names(seq: Array) -> String:
	var out: Array[String] = []
	for b: int in seq:
		out.append(str(h_bname(b)))
	return " ".join(out)


static func h_bname(b: int) -> String:
	match b:
		JOY_BUTTON_DPAD_UP: return "Up"
		JOY_BUTTON_DPAD_DOWN: return "Down"
		JOY_BUTTON_DPAD_LEFT: return "Left"
		JOY_BUTTON_DPAD_RIGHT: return "Right"
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_START: return "Start"
	return str(b)

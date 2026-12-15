extends RefCounted
## [F202] A bounded cooldown for event invitations. Domain code only: plain numbers in a plain
## Dictionary, so the state goes through the save's JSON as it is. Nothing uses it in the game.
##
## Two rules, each can be switched off in the config:
## - Budget: at most `cap` invitations in a burst, one more every `refill_s` of active play.
## - Per thing: an invitation that was ignored may not be offered again for `ignored_s`; each
##   further ignore of the same thing multiplies that by `growth`, up to `max_s`. Following an
##   invitation clears that thing's count.
##
## Bounded in every direction: no cooldown is ever longer than `max_s`, the budget never holds
## more than `cap`, and at most `max_things` things are remembered (the one closest to free is
## dropped first). So no saved value, however wrong, can silence invitations for longer than
## `max_s` plus one refill.
##
## Time only moves in tick(). The caller ticks during active play and not while paused, in a
## menu or in a flight, exactly where the director's own countdown stands still.

const DEFAULTS := {"cap": 3.0, "refill_s": 1200.0, "ignored_s": 900.0, "growth": 2.0, "max_s": 7200.0, "max_things": 16}


static func cfg(over: Dictionary = {}) -> Dictionary:
	var c: Dictionary = DEFAULTS.duplicate()
	for k: Variant in over:
		c[k] = over[k]
	return c


static func fresh(c: Dictionary) -> Dictionary:
	return {"tokens": float(c.cap), "things": {}}


static func _num(v: Variant, lo: float, hi: float, fallback: float) -> float:
	if not (v is float or v is int):
		return fallback
	var f := float(v)
	return clampf(f, lo, hi) if is_finite(f) else fallback


## What a load hands back, made safe: wrong types, negative, huge or non-finite numbers and
## extra things are cut to the bounds. A good state comes back unchanged.
static func clean(raw: Variant, c: Dictionary) -> Dictionary:
	var out: Dictionary = fresh(c)
	if not (raw is Dictionary):
		return out
	out.tokens = _num((raw as Dictionary).get("tokens"), 0.0, float(c.cap), float(c.cap))
	var things: Variant = (raw as Dictionary).get("things")
	if things is Dictionary:
		for k: Variant in things:
			var t: Variant = things[k]
			if not (t is Dictionary):
				continue
			var left := _num((t as Dictionary).get("left"), 0.0, float(c.max_s), 0.0)
			var n := int(_num((t as Dictionary).get("n"), 0.0, 64.0, 0.0))
			if left > 0.0 or n > 0:
				out.things[str(k)] = {"left": left, "n": n}
	_trim(out, c)
	return out


static func _trim(st: Dictionary, c: Dictionary) -> void:
	var things: Dictionary = st.things
	while things.size() > int(c.max_things):
		var drop: Variant = null
		var least := INF
		for k: Variant in things:
			if float(things[k].left) < least:
				least = float(things[k].left)
				drop = k
		things.erase(drop)


## Active play only.
static func tick(st: Dictionary, dt: float, c: Dictionary) -> void:
	if dt <= 0.0 or not is_finite(dt):
		return
	if float(c.refill_s) > 0.0:
		st.tokens = minf(float(c.cap), float(st.tokens) + dt / float(c.refill_s))
	for k: Variant in st.things:
		var t: Dictionary = st.things[k]
		t.left = maxf(0.0, float(t.left) - dt)


## May any invitation start now?
static func allows(st: Dictionary, c: Dictionary) -> bool:
	return float(c.refill_s) <= 0.0 or float(st.tokens) >= 1.0


## Is this one thing resting after being ignored?
static func blocked(st: Dictionary, what: String) -> bool:
	return st.things.has(what) and float(st.things[what].left) > 0.0


## Seconds of active play until this thing, or anything at all, may be offered.
static func wait_s(st: Dictionary, c: Dictionary, what: String = "") -> float:
	var w := 0.0
	if not allows(st, c):
		w = (1.0 - float(st.tokens)) * float(c.refill_s)
	if what != "" and st.things.has(what):
		w = maxf(w, float(st.things[what].left))
	return w


## An invitation started (not one put back after a load).
static func invited(st: Dictionary, _what: String, c: Dictionary) -> void:
	if float(c.refill_s) > 0.0:
		st.tokens = maxf(0.0, float(st.tokens) - 1.0)


## The invitation ended: followed (the thing was done) or ignored (it timed out).
static func outcome(st: Dictionary, what: String, followed: bool, c: Dictionary) -> void:
	if followed:
		st.things.erase(what)
		return
	if float(c.ignored_s) <= 0.0:
		return
	var n: int = int(st.things.get(what, {}).get("n", 0))
	var rest := minf(float(c.max_s), float(c.ignored_s) * pow(maxf(1.0, float(c.growth)), float(mini(n, 32))))
	st.things[what] = {"left": rest, "n": mini(n + 1, 64)}
	_trim(st, c)

extends RefCounted
## [F231] Synthetic input traces: the alphabet, a seeded generator, the model of what the player's
## hand and the screen are doing (so every step has an expected answer), and a reducer that cuts a
## failing trace to the fewest events that still fail (ddmin). No game object here; the runner
## (trace_runner.gd) plays a trace on the real Patch, SphereInput and InputGuard.
##
## Events (strings):
##   W+ W-          the W key goes down / up
##   SHIFT+ SHIFT-  boost
##   STICK+ STICK-  left stick pushed forward / let go (controller 0)
##   TRIG+ TRIG-    right trigger (scoop)
##   MOUSE+ MOUSE-  left mouse button (scoop)
##   TAPM TAPT      a short scoop tap with the mouse / the trigger (toggle scoop)
##   FOCUS- FOCUS+  the window loses focus / gets it back. While it is away key events do not
##                  arrive (a key let go then is a lost release); controller events still do
##                  (ASSUMPTION about desktop engines, see docs/fable/F231.md).
##   SCREEN+ SCREEN-    a screen that writes input.enabled = false / = true (rocket, first seed...)
##   CMD+ CMD-          the Command view (enabled = false / = cam.input_enabled)
##   FILM+ FILM-        a film (enabled and cam.input_enabled = false / = true)
##   HOLD+ HOLD-        Lumi held only (cine_hold), keys not taken
##   PAUSE+ PAUSE-      the pause menu (tree paused)
##   PAD- PAD+          controller 0 disconnects / reconnects. While it is gone its events do not
##                      arrive. On disconnect the engine drops that device's action states (4.7
##                      source); emulated in the runner.

const HAND := ["W", "SHIFT", "STICK", "TRIG", "MOUSE"]
const WORLD := ["FOCUS", "SCREEN", "CMD", "FILM", "HOLD", "PAUSE", "PAD"]
const OWNERS := ["SCREEN", "CMD", "FILM"]
const TAP_S := 0.05


class State:
	var hand := {"W": false, "SHIFT": false, "STICK": false, "TRIG": false, "MOUSE": false}
	var focus := true
	var pad := true
	var paused := false
	var hold := false
	var open := {}          # owners that are open
	var toggle := false     # model of the toggled scoop (toggle mode)
	var refocus_dead := {}  # keys held through a focus change: need a new press (expected)
	var hold_mode := true
	var taint := {}         # hands that were down across a change of screen, focus or controller

	func clean_walk() -> bool:
		return (hand["W"] and not taint.has("W")) or (hand["STICK"] and pad and not taint.has("STICK"))

	func clean_scoop() -> bool:
		return (hand["MOUSE"] and not taint.has("MOUSE")) or (hand["TRIG"] and pad and not taint.has("TRIG"))

	func clean_boost() -> bool:
		return hand["SHIFT"] and not taint.has("SHIFT")

	func taint_all() -> void:
		for k: String in hand:
			if hand[k]:
				taint[k] = true

	## Whether play has the keys. A hold on Lumi (cine_hold) is not counted: it is meant to stop
	## the scoop, boost and hop only, and the films that use it take the keys as well.
	func play() -> bool:
		return focus and open.is_empty() and not paused

	func hand_walk() -> bool:
		return (hand["W"] and not refocus_dead.has("W")) or (hand["STICK"] and pad)

	func hand_scoop() -> bool:
		return (hand["MOUSE"] and not refocus_dead.has("MOUSE")) or (hand["TRIG"] and pad)

	func hand_boost() -> bool:
		return hand["SHIFT"] and not refocus_dead.has("SHIFT")


## Applies one event to the model. Returns false if the event cannot happen in this state (the
## generator and the reducer then leave it out).
static func apply(s: State, ev: String) -> bool:
	if ev == "TAPM" or ev == "TAPT":
		if s.hold_mode:
			return false  # taps are for the toggle; hold mode uses MOUSE and TRIG
		if not s.focus and ev == "TAPM":
			return false  # that click is the one that brings the window back: not generated
		if ev == "TAPT" and not s.pad:
			return true  # nothing arrives
		if s.play() and not s.hold:
			s.toggle = not s.toggle
		return true
	var name: String = ev.substr(0, ev.length() - 1)
	var on: bool = ev.ends_with("+")
	if name in HAND:
		if s.hand[name] == on:
			return false
		if name == "MOUSE" and not s.focus:
			return false
		if (name == "MOUSE" or name == "TRIG") and not s.hold_mode:
			return false  # toggle mode: taps only, so the expected state stays simple
		s.hand[name] = on
		if not on:
			s.refocus_dead.erase(name)
			s.taint.erase(name)
		else:
			if not s.play() or s.hold or (name in ["STICK", "TRIG"] and not s.pad):
				s.taint[name] = true
			if not s.focus and name in ["W", "SHIFT"]:
				s.refocus_dead[name] = true  # pressed while away: the press went to the other window
		return true
	s.taint_all()
	match name:
		"FOCUS":
			if s.focus == on:
				return false
			s.focus = on
			if not on:
				s.toggle = false  # documented: leaving the window turns a toggled scoop off
				for k: String in ["W", "SHIFT", "MOUSE"]:
					if s.hand[k]:
						s.refocus_dead[k] = true
		"PAD":
			if s.pad == on:
				return false
			s.pad = on
		"PAUSE":
			if s.paused == on:
				return false
			s.paused = on
			s.toggle = false  # expected (F096): the pause menu counts as a screen
		"HOLD":
			if s.hold == on:
				return false
			s.hold = on
			s.toggle = false  # expected (F096)
		_:
			if s.open.has(name) == on:
				return false
			if on:
				s.open[name] = true
			else:
				s.open.erase(name)
			s.toggle = false  # documented: a screen or a film turns a toggled scoop off
	return true


static func alphabet() -> Array[String]:
	var out: Array[String] = ["TAPM", "TAPT"]
	for n: String in HAND + WORLD:
		out.append(n + "+")
		out.append(n + "-")
	return out


## A seeded trace of `n` events that can all happen, then the events that bring play back (every
## screen closed, focus and controller back). The hand is left as it is.
static func generate(seed_n: int, n: int, hold_mode: bool) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var abc: Array[String] = alphabet()
	var s := State.new()
	s.hold_mode = hold_mode
	var out: Array[String] = []
	var guard: int = 0
	while out.size() < n and guard < n * 40:
		guard += 1
		var ev: String = abc[rng.randi() % abc.size()]
		if apply(s, ev):
			out.append(ev)
	return out + closing(s)


static func closing(s: State) -> Array[String]:
	var out: Array[String] = []
	if s.paused:
		out.append("PAUSE-")
	for o: String in OWNERS:
		if s.open.has(o):
			out.append(o + "-")
	if s.hold:
		out.append("HOLD-")
	if not s.focus:
		out.append("FOCUS+")
	if not s.pad:
		out.append("PAD+")
	return out


## Drops events that cannot happen, so any subsequence is a playable trace.
static func legal(trace: Array, hold_mode: bool) -> Array[String]:
	var s := State.new()
	s.hold_mode = hold_mode
	var out: Array[String] = []
	for ev: String in trace:
		if apply(s, ev):
			out.append(ev)
	return out


## ddmin: the shortest subsequence for which `fails` (an async Callable(trace) -> bool) is still true.
static func reduce(trace: Array, fails: Callable) -> Array:
	var cur: Array = trace.duplicate()
	var n: int = 2
	while cur.size() >= 2:
		var chunk: int = maxi(1, int(ceil(float(cur.size()) / n)))
		var cut: bool = false
		var i: int = 0
		while i < cur.size():
			var cand: Array = cur.slice(0, i) + cur.slice(i + chunk)
			if not cand.is_empty() and await fails.call(cand):
				cur = cand
				n = maxi(n - 1, 2)
				cut = true
				break
			i += chunk
		if not cut:
			if chunk == 1:
				break
			n = mini(n * 2, cur.size())
	return cur

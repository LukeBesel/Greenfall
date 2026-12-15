extends RefCounted
## [F159] Bounded deferral for bursts of game events. A prototype: nothing in the game uses it.
##
## hold(signal, argc) takes the listeners of a signal aside and listens in their place. Each
## emission is queued once per listener. drain(), called once a frame, delivers from the front of
## the queue until `budget_us` of handler time is spent, and carries the rest to the next frame.
##
## What is kept:
## - every listener gets every event, with the arguments it was emitted with;
## - order: the queue is first in, first out over (emission, listener in connection order), so a
##   listener sees events in the order they were emitted, and for one event the listeners run in
##   the order they were connected. An event emitted by a handler during a drain joins the back
##   (straight delivery would nest it inside the handler: the one difference in order);
## - one-shot listeners run once; a listener whose object is gone is skipped; a listener that
##   was disconnected through unhook() after the emission does not get it.
## What is bounded:
## - a frame's handler time: at most budget_us plus one handler (the one that crosses the line),
##   while nothing is overdue;
## - an event's wait: at most `max_frames` drains. An overdue event is delivered whatever the
##   budget says, so with too small a budget the time bound gives way, never the delivery.
## What is not kept: an emitter that reads, right after emit(), something a listener was meant to
## have changed, sees the old value until the drain. Hold only signals whose emitters do not.

var budget_us := 4000
var max_frames := 6

var delivered := 0
var carried := 0  # deliveries that waited at least one frame
var forced := 0  # deliveries made past the budget because they were overdue
var max_wait := 0  # frames
var max_drain_us := 0
var max_queue := 0
var frame := 0

var _taps: Array[Dictionary] = []  # {sig: Signal, relay: Callable, listeners: [{call, once, live}]}
var _queue: Array[Array] = []  # [frame queued, listener record, args]
var _head := 0
var _draining := false


func hold(sig: Signal, argc: int) -> void:
	var tap := {"sig": sig, "listeners": []}
	var gate := self
	match argc:
		0: tap["relay"] = func() -> void: gate._heard(tap, [])
		1: tap["relay"] = func(a: Variant) -> void: gate._heard(tap, [a])
		2: tap["relay"] = func(a: Variant, b: Variant) -> void: gate._heard(tap, [a, b])
		3: tap["relay"] = func(a: Variant, b: Variant, c: Variant) -> void: gate._heard(tap, [a, b, c])
		_: tap["relay"] = func(a: Variant, b: Variant, c: Variant, d: Variant) -> void: gate._heard(tap, [a, b, c, d])
	_taps.append(tap)
	_adopt(tap)
	sig.connect(tap["relay"])


## Takes aside listeners connected since the last look. They kept their place behind the relay, so
## an event emitted in between reached them directly.
func _adopt(tap: Dictionary) -> void:
	var sig: Signal = tap.sig
	for conn: Dictionary in sig.get_connections():
		var c: Callable = conn["callable"]
		if tap.has("relay") and c == tap["relay"]:
			continue
		(tap.listeners as Array).append({"call": c, "once": (int(conn["flags"]) & Object.CONNECT_ONE_SHOT) != 0, "live": true})
		sig.disconnect(c)


## Disconnects a held listener (what signal.disconnect would have done).
func unhook(sig: Signal, c: Callable) -> bool:
	for tap: Dictionary in _taps:
		if tap.sig == sig:
			for l: Dictionary in tap.listeners:
				if l.live and l.call == c:
					l.live = false
					return true
	return false


func _heard(tap: Dictionary, args: Array) -> void:
	for l: Dictionary in tap.listeners:
		if l.live:
			_queue.append([frame, l, args])
	max_queue = maxi(max_queue, pending())


func pending() -> int:
	return _queue.size() - _head


## Once a frame. Returns the handler time spent, in microseconds.
func drain() -> int:
	if _draining:
		return 0
	_draining = true
	for tap: Dictionary in _taps:
		_adopt(tap)
	var t0 := Time.get_ticks_usec()
	var spent := 0
	while _head < _queue.size():
		var item: Array = _queue[_head]
		var waited := frame - int(item[0])
		var overdue := waited >= max_frames
		if spent >= budget_us and not overdue:
			break
		_head += 1
		var l: Dictionary = item[1]
		if not l.live or not (l.call as Callable).is_valid():
			continue
		if l.once:
			l.live = false
		(l.call as Callable).callv(item[2])
		delivered += 1
		if waited > 0:
			carried += 1
		if spent >= budget_us:
			forced += 1
		max_wait = maxi(max_wait, waited)
		spent = Time.get_ticks_usec() - t0
	if _head > 256 or _head == _queue.size():
		_queue = _queue.slice(_head)
		_head = 0
	max_drain_us = maxi(max_drain_us, spent)
	frame += 1
	_draining = false
	return spent


## Delivers everything and puts every live listener back on its signal, in its old order.
func release() -> void:
	var keep_budget := budget_us
	budget_us = 1 << 60
	while pending() > 0:
		drain()
	budget_us = keep_budget
	for tap: Dictionary in _taps:
		var sig: Signal = tap.sig
		var later: Array = []
		for conn: Dictionary in sig.get_connections():
			if conn["callable"] != tap["relay"]:
				later.append(conn)
				sig.disconnect(conn["callable"])
		sig.disconnect(tap["relay"])
		for l: Dictionary in tap.listeners:
			if l.live and (l.call as Callable).is_valid():
				sig.connect(l.call, Object.CONNECT_ONE_SHOT if l.once else 0)
		for conn: Dictionary in later:
			sig.connect(conn["callable"], int(conn["flags"]) & ~Object.CONNECT_REFERENCE_COUNTED)
	_taps.clear()

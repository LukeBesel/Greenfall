extends RefCounted
## F102. The 60 second Bot Bay build replayed frame by frame on the real SphereFleet._process,
## with the real Bay sign and the real bench row read at every frame.
## Frame sequences: "30", "60", "144" (steady), "irregular" (seeded: 1/240 s to 1/10 s with a
## hitch of up to half a second now and then).

const Rig := preload("res://tools/fable/f101/bay_rig.gd")

var rig: RefCounted
var toasts := 0


func _init(p_rig: RefCounted) -> void:
	rig = p_rig


func _on_toast(text: String, _kind: String) -> void:
	if text.contains("ready"):
		toasts += 1


## Frame lengths in seconds, enough of them to pass `total` s.
static func frames(kind: String, total: float, p_seed: int = 1) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var t := 0.0
	while t < total:
		var d := 1.0 / float(kind) if kind != "irregular" else \
			(rng.randf_range(0.1, 0.5) if rng.randf() < 0.02 else rng.randf_range(1.0 / 240.0, 0.1))
		out.append(d)
		t += d
	return out


## What the player is shown and what the Bay would do, read without changing anything.
func look(with_row: bool = true) -> Dictionary:
	var order: Dictionary = rig.fleet.bay_orders().get(rig.bay.key, {})
	rig.bay._refresh_order_sign()
	var row := {"state": "ready" if float(order.get("left", 1.0)) <= 0.0 else "busy"}
	if with_row:
		for item: Dictionary in BenchBots.rows(rig.fleet, rig.bay.build_point):
			if item.id == "build_scoopie":
				row = item
	return {"left": float(order.get("left", -1.0)), "sign": str(rig.bay._order_sign.text), "row": str(row.get("state", "")),
		"sign_ready": not str(rig.bay._order_sign.text).contains(":"), "can_release": float(order.get("left", 1.0)) <= 0.0}


## Plays one sequence from payment. `save_every` > 0 sends the save through JSON every that many
## frames. Returns {ready_at, ready_frame, overshoot, max_frame, at_5999: look(), drift,
## toasts, mismatch (frames where sign, row and release disagreed), early (a release that went
## through before 60 s of frames)}.
func play(seq: PackedFloat64Array, save_every: int = 0) -> Dictionary:
	rig.start(0)
	toasts = 0
	EventBus.toast.connect(_on_toast)
	var out := {"ready_at": -1.0, "ready_frame": -1, "mismatch": 0, "early": false, "drift": 0.0, "max_frame": 0.0, "at_5999": {}, "save_drift": 0.0}
	if not rig.fleet.start_order(rig.bay, "scoopie"):
		EventBus.toast.disconnect(_on_toast)
		return out
	var t := 0.0
	for i: int in seq.size():
		var d := seq[i]
		rig.fleet._process(d)
		t += d
		out.max_frame = maxf(out.max_frame, d)
		if save_every > 0 and i % save_every == 0:
			var before := float(rig.fleet.bay_orders()[rig.bay.key].left)
			rig.do_continue()
			out.save_drift = maxf(out.save_drift, absf(float(rig.fleet.bay_orders()[rig.bay.key].left) - before))
		var see := look(t > 58.0 or i % 40 == 0)  # the bench row is the slow read: every frame near the end
		if see.sign_ready != see.can_release or (see.row == "ready") != see.can_release:
			out.mismatch += 1
		if not see.can_release:
			out.drift = maxf(out.drift, absf(see.left - (SphereFleet.ASSEMBLY_SECONDS - t)))
			if t >= 59.99 and out.at_5999.is_empty():
				out.at_5999 = see
				out.at_5999["t"] = t
				if rig.fleet.release_order(rig.bay, "scoopie"):
					out.early = true
		elif out.ready_frame < 0:
			out.ready_at = t
			out.ready_frame = i + 1
	EventBus.toast.disconnect(_on_toast)
	out["overshoot"] = out.ready_at - SphereFleet.ASSEMBLY_SECONDS
	out["toasts"] = toasts
	out["released"] = rig.fleet.release_order(rig.bay, "scoopie")
	out["again"] = rig.fleet.release_order(rig.bay, "scoopie")
	out["robots"] = rig.fleet.count("scoopie")
	return out

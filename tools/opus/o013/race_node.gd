extends Node
## O013 driver: the reference run, then one Continue per save frame k (the autosave's call at
## frame k, a fresh GameState, SaveManager.load_game, the yard rebuilt as Continue builds it, play
## on until quiet). Checks per case:
##   continue: the bale identities and the wallet right after the load equal those at the save;
##   conserve: every identity ends exactly once (paid at the scale, recycled, or still held), none
##             paid before the save comes back after it, and the reference's identities all exist;
##   cubes:    the wallet's cubes equal the independent sum over fates (scale: value x sell factor,
##             recycler: value x cube_mult);
##   route:    which identities went to the recycler (informational: a reroute is not a loss).
## Writes a JSON summary and prints one line per failing frame.

const Rig := preload("res://tools/opus/o013/race_rig.gd")
const PLAY_TO: int = 420


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _ready() -> void:
	SaveManager.set_process(false)  # no timer autosave behind the rig's own
	var out: String = _arg("o013-out", "/tmp/o013.json")
	var k0: int = int(_arg("o013-from", "0"))
	var k1: int = int(_arg("o013-to", str(PLAY_TO)))
	var step: int = int(_arg("o013-step", "1"))
	var t0 := Time.get_ticks_msec()
	var ref: Dictionary = await run_case(-1)
	print("[o013] reference ", JSON.stringify(ref))
	var cases: Array = []
	var bad: int = 0
	var rerouted: int = 0
	for k: int in range(k0, k1, step):
		var r: Dictionary = await run_case(k)
		var fails := check(ref, r)
		r["k"] = k
		r["fails"] = fails
		if not fails.is_empty():
			bad += 1
			print("[o013] k=%d FAIL %s | at save %s | after load %s" % [k, JSON.stringify(fails), JSON.stringify(r["at_save"]["holdings"]), JSON.stringify(r["after_load"]["holdings"])])
		if str(r["recycled_ids"]) != str(ref["recycled_ids"]):
			rerouted += 1
		cases.append(r)
	var summary := {"ref": ref, "cases": cases, "bad": bad, "rerouted": rerouted, "n": cases.size(),
		"ms": Time.get_ticks_msec() - t0, "godot": Engine.get_version_info().string, "seed": Rig.SEED,
		"from": k0, "to": k1, "step": step, "variant": _arg("o013-variant", "A")}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(summary, " "))
	f.close()
	print("[o013] %d cases, %d failing, %d rerouted, %d ms -> %s" % [cases.size(), bad, rerouted, summary["ms"], out])
	get_tree().quit(1 if bad > 0 else 0)


## k < 0: the uninterrupted reference. Else save at frame k, Continue, play on.
func run_case(k: int) -> Dictionary:
	SaveManager.delete_save()
	GameState.new_game()
	var rig: Node = Rig.new()
	rig.variant = _arg("o013-variant", "A")
	add_child(rig)
	rig.build(true)
	rig.start_tracking()
	var res: Dictionary = {}
	var fates: Array = []
	if k < 0:
		await rig.play(0, PLAY_TO)
		res["frames"] = await rig.drain(PLAY_TO)
	else:
		await rig.play(0, k)
		res["at_save"] = rig.ledger()
		res["fates_before"] = rig.fates.duplicate()
		fates.append_array(rig.fates)
		res["trace_before"] = rig.trace.duplicate()
		var ok: bool = Rig.autosave()
		var at: Vector3 = rig.player.global_position
		rig.teardown()
		GameState.new_game()
		var loaded := SaveManager.load_game()
		rig.fates.clear()
		rig.trace.clear()
		rig.build(false, at)
		rig.start_tracking()
		res["save_ok"] = ok and loaded
		res["after_load"] = rig.ledger()
		await rig.play(k, maxi(k, PLAY_TO))
		res["frames"] = await rig.drain(maxi(k, PLAY_TO))
	fates.append_array(rig.fates)
	res.merge(rig.ledger())
	res["fates"] = fates
	res["trace"] = rig.trace
	res["sell_factor"] = rig._sf
	var rec: Array = []
	for fa: Array in fates:
		if fa[1] == "recycler":
			rec.append(fa[0])
	rec.sort()
	res["recycled_ids"] = rec
	rig.teardown()
	remove_child(rig)
	rig.free()
	return res


static func ids(holdings: Array) -> Array:
	var out: Array = []
	for h: Array in holdings:
		if not (h[0] in ["chest", "baler_store"]):
			out.append(str(h[1]))
	out.sort()
	return out


static func check(ref: Dictionary, r: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	if not r.get("save_ok", true):
		d["save_ok"] = false
	if r.has("at_save"):
		var a: Dictionary = r["at_save"]
		var b: Dictionary = r["after_load"]
		if str(ids(a["holdings"])) != str(ids(b["holdings"])):
			d["continue_ids"] = [ids(a["holdings"]), ids(b["holdings"])]
		for key: String in ["cubes", "parts", "cubes_cashed", "bales_recycled"]:
			# 0.002: BigNum arithmetic leaves ~1e-15 relative that the save's round trip removes
			# (31.5625 - 3e-15 snapped to 0.001 reads 31.562 before and 31.563 after).
			if absf(float(a[key]) - float(b[key])) > 0.002:
				d["continue_" + key] = [a[key], b[key]]
		for h: Array in a["holdings"]:
			if h[0] in ["chest", "baler_store"]:
				var same := false
				for h2: Array in b["holdings"]:
					same = same or (h2[0] == h[0] and absf(float(h2[1]) - float(h[1])) < 0.01)
				if not same:
					d["continue_" + str(h[0])] = [a["holdings"], b["holdings"]]
		var before: Array = []
		for fa: Array in r["fates_before"]:
			before.append(fa[0])
		for i: String in ids(b["holdings"]):
			if i in before:
				d["paid_and_back"] = d.get("paid_and_back", []) + [i]
		for t: String in r["trace_before"]:
			d["trace_before"] = d.get("trace_before", []) + [t]
	# Conservation over the whole run.
	var all_ids: Array = []
	for fa: Array in r["fates"]:
		all_ids.append(str(fa[0]))
	all_ids.append_array(ids(r["holdings"]))
	all_ids.sort()
	var ref_ids: Array = []
	for fa: Array in ref["fates"]:
		ref_ids.append(str(fa[0]))
	ref_ids.append_array(ids(ref["holdings"]))
	ref_ids.sort()
	if str(all_ids) != str(ref_ids):
		d["conserve"] = [ref_ids, all_ids]
	var expect: float = 0.0
	var cube_mult: float = float(Economy.read_json("res://data/stations.json").get("recycler", {}).get("cube_mult", 0.25))
	for fa: Array in r["fates"]:
		expect += float(fa[0]) * (cube_mult if fa[1] == "recycler" else float(r["sell_factor"]))
	if absf(expect - float(r["cubes"])) > 0.01:
		d["cubes_vs_fates"] = [snappedf(expect, 0.001), r["cubes"]]
	if str(r["recycled_ids"]) == str(ref["recycled_ids"]) and absf(float(r["parts"]) - float(ref["parts"])) > 0.002:
		d["parts_same_route"] = [ref["parts"], r["parts"]]
	for t: String in r["trace"]:
		d["trace"] = d.get("trace", []) + [t]
	return d

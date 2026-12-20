extends RefCounted
## O176 driver (loaded at runtime by tools/opus/o176/probe.gd once the globe is up).
## Per stage k = 0..far bases: wake far base k for free (HubPurpose.wake, the real path: HubPlan,
## SiteManager.set_built, set_level), save the slot for real (SaveManager.save_game), read it back
## (SaveManager.read_world) into the telescope's snapshot (RemoteProgress.snapshot_from_save) and
## forecast `T` seconds away (RemoteProgress.pending: the telescope's "Waiting for you"), then land
## for real (RemoteProgress.arrive with the loaded OrbitCrews and SiteManager after `T` seconds
## added by RemoteProgress.add_away) and compare with an independent wallet ledger.
## A second pass ("late wake") forecasts from the save, then wakes one more base before landing:
## the trade bonus changes between the telescope's reading and the landing.

var g: Node
var so: Node
var fails: int = 0
var rows: Array = []


func _init(p_globe: Node, p_so: Node) -> void:
	g = p_globe
	so = p_so


func _arg_f(k: String, dv: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return dv


func _wallet() -> float:
	return GameState.get_currency("cubes").to_float()


func _patched() -> bool:
	for m: Dictionary in (load("res://systems/remote_progress.gd") as Script).get_script_method_list():
		if str(m["name"]) == "away_trade_mult":
			return true
	return false


func _forecast(w: Dictionary, t: float) -> Dictionary:
	var d: Dictionary = SaveManager.read_world(SaveManager.slot_path())
	var snap: Dictionary = RemoteProgress.snapshot_from_save(d, w)
	var wt: Dictionary = w.duplicate(true)
	wt.erase("landing_claim")
	wt["away_s"] = 0.0
	RemoteProgress.add_away(wt, t)
	var p: Dictionary = RemoteProgress.pending(snap, wt)
	p["money"] = float(p["cubes"]) + float(p["waiting_value"])
	p["snap_built"] = ((d.get("orbit", {}) as Dictionary).get("site_state", {}) as Dictionary).get("built", [])
	return p


func _land(w: Dictionary, t: float) -> Dictionary:
	w["away_s"] = 0.0
	RemoteProgress.add_away(w, t)
	var c0: float = _wallet()
	var res: Dictionary = RemoteProgress.arrive(so.get("crews"))
	res["paid"] = _wallet() - c0
	return res


func _raw(t: float) -> float:
	# The fleet's away pay before any trade multiplier: the same CrewRate maths per hub.
	var crew: Object = (so.get("crews") as Object).get("crew")
	var fleet: Array = []
	for u: Dictionary in crew.call("robots"):
		fleet.append({"type": u["type"], "tier": u["tier"], "role": u["role"]})
	var r: Dictionary = CrewRate.fleet_work(fleet, t, INF, RemoteProgress.factor())
	return float(r["cubes"]) + float(r["waiting_value"])


func _row(tag: String, k: int, mult: float, f: Dictionary, a: Dictionary, raw: float) -> void:
	var fm: float = float(f["money"])
	var paid: float = float(a.get("paid", 0.0))
	var diff: float = (paid - fm) / fm if fm > 0.0 else (0.0 if paid == 0.0 else INF)
	var line := "[o176] %s k=%d trade_mult=%.4f forecast=%.3f (cells %d, gain %.5f) paid=%.3f (cells %d, gain %.5f) paid/forecast-1=%+.5f decided(raw x mult)=%.3f paid/decided=%.4f snap_built=%s" % [
		tag, k, mult, fm, int(f.get("cells", 0)), float(f.get("gain", 0.0)), paid, int(a.get("cells", 0)), float(a.get("pct_gain", 0.0)),
		diff, raw * mult, paid / (raw * mult) if raw * mult > 0.0 else 0.0, str(f["snap_built"])]
	print(line)
	rows.append({"tag": tag, "k": k, "mult": mult, "forecast": fm, "paid": paid, "diff": diff, "decided": raw * mult})
	# Divergence between what the telescope showed and what landing paid.
	if absf(diff) > 0.01:
		fails += 1
		print("[o176] FAIL %s k=%d: telescope forecast %.3f, landing paid %.3f (%+.2f %%)" % [tag, k, fm, paid, diff * 100.0])


func run(tree: SceneTree) -> int:
	var t: float = _arg_f("o176-t", 600.0)
	var waited: int = 0
	while (SaveManager.loading() or SaveManager.in_flight()) and waited < 3000:
		await tree.process_frame
		waited += 1
	print("[o176] waited %d frames for the loader (loading=%s)" % [waited, SaveManager.loading()])
	var crews: Object = so.get("crews")
	var crew: Object = crews.get("crew")
	var sites: Object = so.get("sites")
	var sm: SiteManager = g.get("site_manager")
	var purpose: Object = sites.get("purpose")
	var hub: int = int(crew.get("hub_cell"))
	for spec: Array in [["scoopie", 1], ["scoopie", 0], ["haulbug", 0]]:
		crew.call("spawn", spec[0], spec[1], hub, hub)
	CradleMode.persist = true
	var w: Dictionary = CradleMode.current_world()
	print("[o176] patched=%s planet=%s sites=%d hub_cell=%d robots=%d T=%.0f s world=%s slot=%s" % [
		_patched(), sm.planet_id, sm.sites.size(), hub, (crew.call("robots") as Array).size(), t, str(w.get("name", "?")), str(w.get("slot", "?"))])
	var far: Array[int] = []
	for i: int in range(1, sm.sites.size()):
		if not HubPlan.entry(sm.planet_id, i).is_empty():
			far.append(i)
	print("[o176] wakeable far sites: %s" % str(far))
	# Pass 1: wake, save, forecast, land, per stage.
	for k: int in far.size() + 1:
		if k > 0:
			var ok: bool = bool(purpose.call("wake", far[k - 1], true))
			Hub.invalidate_trade_cache()
			if not ok:
				print("[o176] wake of site %d refused" % far[k - 1])
		await tree.process_frame
		if not SaveManager.save_game():
			print("[o176] save failed at k=%d" % k)
			fails += 1
			return fails
		var mult: float = Hub.trade_mult()
		var f: Dictionary = _forecast(w, t)
		var raw: float = _raw(t)
		var a: Dictionary = _land(w, t)
		_row("stage", k, mult, f, a, raw)
		if not SaveManager.save_game():
			fails += 1
	print("[o176] RESULT-TABLE %s" % JSON.stringify(rows))
	return fails

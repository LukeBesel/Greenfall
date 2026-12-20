extends GutTest
## O176 (docs/opus/O176.md): the telescope's forecast for another planet against what landing
## there pays, as the trade bonus (restored far bases, Hub.trade_mult) changes. Real production
## calls: RemoteProgress.snapshot_from_save / pending / away_trade_mult (when the O021 patch is in),
## Hub.trade_mult's data (data/hub.json far_hub). The loaded-globe half (real wake, real save,
## real RemoteProgress.arrive with the real SiteManager) is tools/opus/o176/probe.gd.
##
##  - test_now_*: base 6762a034. The forecast never reads a trade bonus (neither does arrive()).
##  - test_contract_*: with the O021 patch, the forecast follows the SAVED planet's own restored
##    bases and never the trade bonus of the planet Lumi is standing on. Pending until patched.


func _patched() -> bool:
	for m: Dictionary in (load("res://systems/remote_progress.gd") as Script).get_script_method_list():
		if str(m["name"]) == "away_trade_mult":
			return true
	return false


## A Verdance globe save with one crew hub and `k` of 9 far bases restored in site_state.built.
func _save(k: int) -> Dictionary:
	var built: Array = [1]
	for i: int in 9:
		built.append(1 if i < k else 0)
	return {"saved_unix": 1000.0, "current_hub": 0,
		"orbit": {"schema": 1, "planet_id": "verdance",
			"robots": {"v": 1, "robots": [
				{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]},
				{"name": "B", "type": "scoopie", "tier": 0, "hub": 500, "dir": [0, 1, 0]},
				{"name": "C", "type": "haulbug", "tier": 0, "hub": 500, "dir": [0, 1, 0]}]},
			"crew_regions": {"pct": [1200, 10000], "hubs": {"500": [80000.0, 0.0, 3000, 76000.0]}},
			"site_state": {"built": built, "levels": [], "growth": []},
			"hub_worlds": {"0": {"hub_level": 3}}}}


func _money(p: Dictionary) -> float:
	return float(p["cubes"]) + float(p["waiting_value"])


## data/hub.json far_hub: sell_growth^k / pace (Hub.trade_mult's maths for k restored far bases).
func _mult(k: int) -> float:
	var c: Dictionary = Hub._hub_cfg().get("far_hub", {})
	return pow(float(c.get("sell_growth", 1.0)), float(k)) / maxf(0.05, float(c.get("pace", 1.0)))


func test_now_forecast_ignores_every_trade_bonus() -> void:
	if _patched():
		pending("base-only: the O021 patch is in")
		return
	var stay := {"away_s": 600.0}
	var f0: float = _money(RemoteProgress.pending(RemoteProgress.snapshot_from_save(_save(0)), stay))
	assert_gt(f0, 0.0)
	for k: int in range(1, 10):
		var fk: float = _money(RemoteProgress.pending(RemoteProgress.snapshot_from_save(_save(k)), stay))
		assert_almost_eq(fk, f0, 1e-6, "k=%d far bases restored: forecast unchanged (x%.4f decided)" % [k, _mult(k)])


func test_contract_forecast_follows_the_saved_planets_own_bases() -> void:
	if not _patched():
		pending("needs the O021 patch (RemoteProgress.away_trade_mult)")
		return
	var stay := {"away_s": 600.0}
	var raw: float = _money(RemoteProgress.pending(RemoteProgress.snapshot_from_save(_save(0)), stay)) / _mult(0)
	for k: int in 10:
		var snap: Dictionary = RemoteProgress.snapshot_from_save(_save(k))
		assert_almost_eq(float(snap["trade_mult"]), _mult(k), 1e-9)
		var fk: float = _money(RemoteProgress.pending(snap, stay))
		assert_almost_eq(fk / raw, _mult(k), 1e-6 * _mult(k), "k=%d: forecast x sell_growth^k / pace" % k)


## The bonus of the planet Lumi stands on (Hub.trade_mult reads the loaded scene: none in a unit
## test, so 1/pace) never leaks into another planet's forecast; a JSON round trip of the save
## (what SaveManager writes: floats in built) gives the same forecast.
func test_forecast_independent_of_the_current_planet_and_of_json() -> void:
	var stay := {"away_s": 600.0}
	for k: int in [0, 3, 9]:
		var s: Dictionary = _save(k)
		var a: float = _money(RemoteProgress.pending(RemoteProgress.snapshot_from_save(s), stay))
		var b: float = _money(RemoteProgress.pending(RemoteProgress.snapshot_from_save(JSON.parse_string(JSON.stringify(s))), stay))
		assert_almost_eq(b, a, 1e-9 * maxf(1.0, a), "k=%d JSON round trip" % k)
		Hub.invalidate_trade_cache()
		var here: float = Hub.trade_mult()
		var c: float = _money(RemoteProgress.pending(RemoteProgress.snapshot_from_save(s), stay))
		assert_almost_eq(c, a, 1e-9 * maxf(1.0, a), "k=%d: current planet's trade_mult %.4f does not leak" % [k, here])

extends Node
## O123 driver. For each profile (W2, W2o, W3, W3gap) and evidence mode (headless, globe, bare):
## builds it with real flights, then for each named case (both profile copies lost, plus one
## extra damage) restores the pristine folder, applies the case and records:
##   recon    IndexRecovery.reconstruct: ok / refusals, and whether it equals the original index
##   base     what this SHA does: title Continue as a fresh launch, then a flight to every other
##            planet of the original route (worlds made, duplicated planets, Parts vs intact)
##   adopted  (ok cases) the same Continue + flights with the recovered profile in place
## Plus O012's 36 profile-pair damages (6 kinds x 6 kinds) on W2 headless and W2 globe.

const Fixture := preload("res://tools/opus/o123/fixture.gd")
const Recovery := preload("res://systems/opus/o123/index_recovery.gd")
const KINDS := ["missing", "zero", "half", "garbage", "shape", "empty"]

var _args := {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o123-"):
			_args[a.get_slice("=", 0).trim_prefix("--o123-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o123] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	var rows: Array = []
	var modes := ["headless", "globe", "bare"]
	var names: Array = Fixture.SPECS.keys()
	if _args.has("quick"):
		modes = ["globe"]
		names = ["W2"]
	for mode: String in modes:
		for nm: String in names:
			var built := {}
			var err := Fixture.build(nm, mode, built)
			if err != "":
				push_error("[o123] build %s %s: %s" % [nm, mode, err])
				get_tree().quit(10)
				return
			var pristine: Dictionary = built["profile"]
			var files: Dictionary = built["files"]
			var ref := _outcome(pristine, false, {})
			print("[o123] %s/%s worlds=%s files=%s" % [nm, mode, str(_planets(pristine.get("worlds", []))), str(files.keys())])
			for c: String in Fixture.CASES:
				Fixture.restore(files)
				var expect := Fixture.apply_case(c, pristine, mode)
				if expect == "skip":
					continue
				rows.append(_row(nm, mode, c, expect, pristine, ref, files))
			if nm == "W2" and mode != "bare":
				for k1: String in KINDS:
					for k2: String in KINDS:
						Fixture.restore(files)
						Fixture.damage("profile.save", k1, files, 12)
						Fixture.damage("profile.save.bak", k2, files, 13)
						rows.append(_row(nm, mode, "pair:%s+%s" % [k1, k2], "", pristine, ref, files))
	var f := FileAccess.open(str(_args.get("out", "/tmp/o123.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f = null
	print("[o123] %d rows written" % rows.size())
	get_tree().quit(0)


func _row(nm: String, mode: String, c: String, expect: String, pristine: Dictionary, ref: Dictionary, files: Dictionary) -> Dictionary:
	var damaged := Fixture.snapshot()
	var r := Recovery.reconstruct(Fixture.dir())
	var equal: bool = bool(r["ok"]) and _same(r, pristine)
	var reasons: Array = []
	for x: Dictionary in r["refusals"]:
		reasons.append(x["reason"])
	var row := {"profile": nm, "mode": mode, "case": c, "expect": expect, "ok": r["ok"], "equal": equal,
		"receipt_equal": bool(r["ok"]) and JSON.stringify(r["campaign_parts"]) == JSON.stringify(CradleMode.CampaignParts.receipt(pristine)),
		"reasons": reasons, "refusals": r["refusals"]}
	# The same slot files with the original profile copies back: what the player should get.
	var same_slots := damaged.duplicate()
	for nm2: String in ["profile.save", "profile.save.bak"]:
		same_slots.erase(nm2)
		if files.has(nm2):
			same_slots[nm2] = files[nm2]
	Fixture.restore(same_slots)
	var intact := _outcome(pristine, false, {})
	row["intact"] = intact
	Fixture.restore(damaged)
	row["base"] = _outcome(pristine, false, intact)
	if r["ok"]:
		Fixture.restore(damaged)
		var ad := _outcome(pristine, true, intact, r["profile"])
		# Only the lost profile knew a receipt newer than every loadable checkpoint (the newest
		# slot file itself was damaged). The recovery then carries the loadable checkpoint's own
		# Parts, consistent with the world state that is loaded; never more than that.
		var gap := _amount(r["campaign_parts"]) - _amount(CradleMode.CampaignParts.receipt(pristine))
		ad["receipt_gap"] = gap
		ad["consistent"] = ad["worlds_end"] == intact["worlds_end"] and ad["slots_end"] == intact["slots_end"] \
			and ad["planet"] == intact["planet"] and not ad["dup"] and absf(float(ad["parts_delta"]) - gap) < 0.0001
		row["adopted"] = ad
	var undetectable := expect == "undetectable" and bool(r["ok"])
	row["verdict_ok"] = undetectable or (expect == "" and equal) or (expect != "" and not r["ok"] and expect in reasons)
	return row


func _same(r: Dictionary, pristine: Dictionary) -> bool:
	return Recovery.identity(r["worlds"]) == Recovery.identity(pristine.get("worlds", [])) \
		and int(r["current"]) == int(pristine.get("current", 0))


static func _amount(r: Dictionary) -> float:
	return BigNum.from_serialized(r.get("amount")).to_float() if not r.is_empty() else 0.0


static func _planets(ws: Array) -> Array:
	var out: Array = []
	for w: Dictionary in ws:
		out.append(str(w.get("planet", "verdance")))
	return out


## Title Continue (as a fresh launch), then fly to every other planet of the original index.
func _outcome(pristine: Dictionary, adopt: bool, ref: Dictionary, recovered: Dictionary = {}) -> Dictionary:
	Fixture.relaunch()
	if adopt:
		CradleMode.profile = CradleMode.from_dict(recovered)
		CradleMode.apply_current()
	var saved := CradleMode.read_continue_save()
	var ok := not saved.is_empty() and SaveManager.load_game()
	var out := {"continue": ok, "planet": Homeward.current_planet(), "slot": SaveManager.slot,
		"parts_at_continue": GameState.get_currency("parts").to_float(), "drive": Homeward.drive(),
		"marker": GameState.orbit.get("o123_marker"), "flights": []}
	for w: Dictionary in pristine.get("worlds", []):
		var k: int = 0 if not w.has("planet") else Fixture.PLANET_IDS.find(str(w["planet"]))
		if k == Homeward.current_planet():
			continue
		var flew := Homeward.travel_to_planet(k, null)
		if flew:
			OrbitSites.prepare_arrival()
		var ps := _planets(CradleMode.worlds())
		# A second world for k: the flight landed in another slot while k's own slot is still on disk.
		var own := Fixture.slot_of(pristine, k)
		var dup := flew and SaveManager.slot != own and SaveManager.has_save(own)
		for p: String in ps:
			if ps.count(p) > 1:
				dup = true
		(out["flights"] as Array).append({"to": k, "flew": flew, "worlds": ps, "slot": SaveManager.slot,
			"dup": dup, "parts": GameState.get_currency("parts").to_float(), "marker": GameState.orbit.get("o123_marker")})
	# The profile written again (any later save_profile), then a fresh launch and the same flights:
	# a hold or a recovered index must survive the rewrite.
	CradleMode.save_profile()
	Fixture.relaunch()
	var again := not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()
	var dup2 := false
	for w: Dictionary in pristine.get("worlds", []):
		var k: int = 0 if not w.has("planet") else Fixture.PLANET_IDS.find(str(w["planet"]))
		if k == Homeward.current_planet():
			continue
		var flew := Homeward.travel_to_planet(k, null)
		if flew:
			OrbitSites.prepare_arrival()
		var own := Fixture.slot_of(pristine, k)
		dup2 = dup2 or (flew and SaveManager.slot != own and SaveManager.has_save(own))
	out["after_rewrite"] = {"continue": again, "dup": dup2, "worlds": CradleMode.worlds().size()}
	var fl: Array = out["flights"]
	out["dup"] = fl.any(func(x: Dictionary) -> bool: return x["dup"])
	out["parts_end"] = GameState.get_currency("parts").to_float() if fl.is_empty() else float(fl[-1]["parts"])
	out["worlds_end"] = _planets(CradleMode.worlds())
	out["slots_end"] = CradleMode.worlds().map(func(w: Dictionary) -> int: return int(w.get("slot", -1)))
	if not ref.is_empty():
		out["parts_delta"] = float(out["parts_end"]) - float(ref["parts_end"])
		out["same_as_intact"] = out["worlds_end"] == ref["worlds_end"] and out["slots_end"] == ref["slots_end"] \
			and absf(float(out["parts_delta"])) < 0.0001 and out["planet"] == ref["planet"]
	return out

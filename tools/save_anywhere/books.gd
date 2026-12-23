extends RefCounted
## What a player owns and where the story stands, read from the live game, and the comparisons of
## tools/save_anywhere/save_anywhere.gd.

const FullRunLog := preload("res://tools/full_run_log.gd")


static func live(so: SliceOrbit) -> Dictionary:
	var out: Dictionary = FullRunLog.owned(so)
	var p: Patch = so.w.get("patch") as Patch
	var fleet: Fleet = so.w.get("fleet") as Fleet
	out["cubes"] = GameState.get_currency("cubes").to_float()
	out["parts"] = GameState.get_currency("parts").to_float()
	out["planet"] = Homeward.current_planet()
	out["card"] = str((so.w.get("objectives") as Objectives).current().get("id", ""))
	out["step"] = (so.w.get("objectives") as Objectives).step
	out["clean"] = so.globe.field.cleaned_count
	out["carried"] = p.carried.size()
	out["carried value"] = _sum(p.carried)
	out["chest"] = p.compartment.reserved_fill()
	out["bales"] = _bales(so)
	out["bale list"] = "" if out["bales"] == 0.0 else _where(so)
	for t: String in Economy.robot_order:
		out["n_" + t] = fleet.count(t)
	for id: String in Economy.upgrade_defs:
		out["up_" + id] = GameState.level_of(id)
	out["rocket at"] = so.sites.rocket_site()
	out["rocket ours"] = so.sites.rocket_unlocked()
	out["at"] = so.globe.to_dirh(so.call("_lumi_save_pos", p))
	out["machines"] = _machines(so)
	out["relics"] = Homeward.relics().size()
	out["picks"] = Homeward.picks()
	var fab: BotFabricator = BotFabricator.of(so.w)
	out["fabricator"] = JSON.stringify(GameState.flags.get("fabricator", {})) if fab != null else "-"
	return out


static func _sum(list: Array) -> float:
	var v: float = 0.0
	for c: Variant in list:
		if is_instance_valid(c):
			v += (c as JunkCube).value.to_float()
	return v


## Every bale somebody can still be paid for: lying about, carried, in a machine or a robot's arms.
## One the scale has taken is paid already.
static func _bales(so: SliceOrbit) -> float:
	var fl: SphereFleet = so.w.get("fleet") as SphereFleet
	if fl != null and fl.crew != null and fl.crew.bale_view != null:
		fl.crew.bale_view.sync()  # the robots' bales near Lumi as cubes; they come 0.3 s after a load
	var v: float = 0.0
	var shown: Dictionary = {}
	for n: Node in so.w.get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n as JunkCube
		if c != null and not c.is_queued_for_deletion() and not c.claimed:
			v += c.value.to_float()
			shown[c] = true
	var st: Stations = so.w.get("stations") as Stations
	if st != null:
		for m: Variant in [st.conveyor, st.recycler, st.baler]:
			if m != null:
				for d: Dictionary in m.held_dicts():
					v += BigNum.from_serialized(d.get("value", [0.0, 0])).to_float()
	return v


## Where the bales are, for reading a difference (never compared).
static func _where(so: SliceOrbit) -> String:
	var out: PackedStringArray = []
	for n: Node in so.w.get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n as JunkCube
		if c != null and not c.is_queued_for_deletion() and not c.claimed and out.size() < 12:
			out.append("%s %.2f %s" % [c.get_parent().name, c.value.to_float(), str(c.global_position.round())])
	return "; ".join(out)


static func _machines(so: SliceOrbit) -> String:
	var out: PackedStringArray = []
	var st: Stations = so.w.get("stations") as Stations
	if st != null:
		for k: String in ["conveyor", "recycler", "baler"]:
			if st.get(k) != null:
				out.append(k)
	for i: int in so.sites.sm.sites.size():
		if FarYard.is_built(i, FarYard.BIN):
			out.append("bin%d" % i)
	return ",".join(out)


static func progress(so: SliceOrbit) -> Dictionary:
	return {"card": str((so.w.get("objectives") as Objectives).current().get("id", "")), "clean": so.globe.field.cleaned_count,
		"cubes": roundi(GameState.get_currency("cubes").to_float()), "made": int(GameState.stats.get("cubes_made", 0)),
		"bought": int(GameState.stats.get("upgrades_bought", 0)), "robots": int(GameState.stats.get("robots_built", 0))}


# --- Comparing --------------------------------------------------------------------------------------

## What the live game had and the loaded one has not (or has more of).
static func differs(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: String in a:
		if k == "bale list":
			continue
		if k == "at":
			var pa := Vector3(a[k][0], a[k][1], a[k][2])
			var pb := Vector3(b[k][0], b[k][1], b[k][2])
			var m: float = pa.distance_to(pb) * 1500.0
			if m > 6.0 or absf(float(a[k][3]) - float(b[k][3])) > 1.5:
				out.append("Lumi %.1f m away, height %.2f -> %.2f" % [m, a[k][3], b[k][3]])
		elif k == "fabricator" and a[k] != "-" and str(b.get(k, "-")) != "-":
			changed(JSON.parse_string(a[k]), JSON.parse_string(b[k]), "fabricator", out)
		elif a[k] is float and b.get(k) is float:
			if absf(float(a[k]) - float(b[k])) > maxf(0.02, absf(float(a[k])) * 1e-4):
				out.append("%s %s -> %s%s" % [k, str(a[k]), str(b[k]), " (%s)" % str(a.get("bale list", "")) if k == "bales" else ""])
		elif a[k] != b.get(k):
			out.append("%s %s -> %s" % [k, str(a[k]), str(b.get(k))])
	return out


## Paths of the save that a load changes by design or that move with the clock.
const FREE: Array[String] = ["campaign_parts", "saved_unix", "income_ticks", "crew_sale_ticks", "stats.time_played", "orbit.day_t", "orbit.lumi.at", "orbit.lumi.fwd",
	"orbit.robots.robots", "orbit.crew_regions", "flags.time_of_day", "flags.radio", "flags.bench_tabs", "flags.codex", "stats.system_pct", "flags.beetle_wait", "flags.whole_carry", "flags.chapters_seen", "flags.objective_step", "orbit.site_state.sled_mounted", "orbit.site_state.sled_at", "flags.orbit_spin", "flags.orbit_clouds", "stats.distance_m"]


## Key paths of a save that are gone or different when the loaded game writes it again.
static func changed(a: Variant, b: Variant, path: String = "", out: PackedStringArray = []) -> PackedStringArray:
	if path in FREE or out.size() > 60:
		return out
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			var q: String = str(k) if path == "" else "%s.%s" % [path, str(k)]
			if not (b as Dictionary).has(k):
				if not q in FREE:
					out.append("%s gone (was %s)" % [q, str(a[k]).left(80)])
			else:
				changed(a[k], b[k], q, out)
		for k: Variant in b:
			if not (a as Dictionary).has(k) and not ("%s.%s" % [path, str(k)]) in FREE:
				out.append("%s.%s new: %s" % [path, str(k), str(b[k]).left(80)])
	elif a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			out.append("%s has %d entries, was %d" % [path, (b as Array).size(), (a as Array).size()])
		else:
			for i: int in (a as Array).size():
				changed(a[i], b[i], "%s[%d]" % [path, i], out)
	elif (a is float or a is int) and (b is float or b is int):
		if ".rot[" in path or ".cargo.carried[" in path or (path.ends_with(".at[3]") and absf(float(a) - float(b)) < 0.05):
			return out  # a carried bale's place in the world means nothing, a lying one is set down from 2 cm up
		if absf(float(a) - float(b)) > maxf(0.01, absf(float(a)) * 1e-4):
			out.append("%s %s -> %s" % [path, str(a), str(b)])
	elif a != b:
		if path.begins_with("orbit.field.taken.") and _bits(str(a), str(b)) <= 4:
			return out  # the robots took a piece in the frames since the load
		if a is String and (a as String).length() > 60:
			out.append("%s: %s" % [path, _where_differs(a, str(b))])
			return out
		out.append("%s %s -> %s" % [path, str(a).left(60), str(b).left(60)])
	return out


## In how many bits two base64 masks differ.
static func _bits(a: String, b: String) -> int:
	var x: PackedByteArray = Marshalls.base64_to_raw(a)
	var y: PackedByteArray = Marshalls.base64_to_raw(b)
	if x.size() != y.size():
		return 999
	var n: int = 0
	for i: int in x.size():
		var d: int = x[i] ^ y[i]
		while d > 0:
			n += d & 1
			d >>= 1
	return n


## How many bytes of two base64 arrays differ, and the first ones (byte: old > new).
static func _where_differs(a: String, b: String) -> String:
	var x: PackedByteArray = Marshalls.base64_to_raw(a)
	var y: PackedByteArray = Marshalls.base64_to_raw(b)
	var n: int = absi(x.size() - y.size())
	var first: PackedStringArray = []
	for i: int in mini(x.size(), y.size()):
		if x[i] != y[i]:
			n += 1
			if first.size() < 12:
				first.append("%d: %d > %d" % [i, x[i], y[i]])
	return "%d of %d bytes differ (%s)" % [n, x.size(), ", ".join(first)]

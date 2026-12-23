class_name SiteBuilders
extends RefCounted
## [orbD] Which prefab each planet's hubs get and how to build it. PlanetEnvs.build_site calls
## configure(prefab) to wire a SitePrefab's builder/restyler to the planet's own site code:
##   verdance  VerdanceSite.build(parent, id, stage, restoration, opts)        (planet/sites/)
##             [v7planet] and every planet whose data/planets.json site_kit is "towns" (PlanetCfg)
##   rime      RimeHubSite.place(id, root, stage 0-2, restoration, opts)      (p_seas)
##   anvil     AnvilSites.build(site_root, id, stage 1-5, restoration)        (p_anvil)
##   ochre     OchreSites.build(id, root, stage 1-5, restoration)             (p_ochre)
##   tidewell  TideSite.place(id, root, stage 0-2, restoration, opts)         (p_seas)
## Any other planet whose data/planets.json entry lists `sites` with a `script` works too: the
## script's static build/place is called with the argument order its signature shows.
## Stage is always the base level 1..5 here; a `place` builder's 0..2 is mapped (1 -> 0, 2-3 -> 1, 4-5 -> 2).

const VERDANCE_SITES: Array = [
	{"id": "start_yard", "kind": "hub", "size_m": 180, "clear_core_m": 14},
	{"id": "ruin_block", "kind": "hub", "size_m": 108, "clear_core_m": 12},
]


## The planet's site prefab list: [{id, kind, size_m, clear_core_m, script}], hubs first.
static func sites_of(planet_id: String) -> Array:
	if PlanetCfg.uses_towns(planet_id):  # [v7planet] site_kit "towns" (data/planets.json), Verdance's kit
		return _with_script(VERDANCE_SITES, "res://planet/sites/verdance_site.gd")
	var e: Dictionary = PlanetEnvs.entry(planet_id)
	var raw: Variant = e.get("sites", [])
	var out: Array = []
	if raw is Array:
		for s: Variant in raw:
			if s is Dictionary:
				out.append((s as Dictionary).duplicate())
	elif raw is Dictionary:
		var scr: String = str((raw as Dictionary).get("script", ""))
		var src: Dictionary = raw
		if (raw as Dictionary).get("list") is Dictionary:  # Ochre: {script, api, list: {id: {...}}}
			src = (raw as Dictionary)["list"]
		for k: String in src:
			var v: Variant = src[k]
			if v is Dictionary:
				var d: Dictionary = (v as Dictionary).duplicate()
				d["id"] = k
				if not d.has("script"):
					d["script"] = scr
				if not d.has("kind"):  # no kind given: "hub..." ids are hub bases, the rest landmarks
					d["kind"] = "hub" if k.begins_with("hub") else "landmark"
				if not d.has("size_m") and d.has("diameter_m"):
					d["size_m"] = d["diameter_m"]
				out.append(d)
	var hubs: Array = out.filter(func(d: Dictionary) -> bool: return str(d.get("kind", "hub")) == "hub")
	var rest: Array = out.filter(func(d: Dictionary) -> bool: return str(d.get("kind", "hub")) != "hub")
	return hubs + rest


static func _with_script(list: Array, path: String) -> Array:
	var out: Array = []
	for d: Dictionary in list:
		var c: Dictionary = d.duplicate()
		c["script"] = path
		out.append(c)
	return out


static func find(planet_id: String, site_id: String) -> Dictionary:
	for d: Dictionary in sites_of(planet_id):
		if str(d.get("id", "")) == site_id:
			return d
	return {}


## The prefab a hub gets: hub 0 the planet's first hub site; the others cycle through the hub
## sites (Verdance: ruin_block for every hub after the start yard, seeded per hub).
static func site_for_hub(planet_id: String, hub_index: int) -> String:
	var list: Array = sites_of(planet_id)
	if list.is_empty():
		return ""
	var hubs: Array = list.filter(func(d: Dictionary) -> bool: return str(d.get("kind", "hub")) == "hub")
	if hubs.is_empty():
		hubs = list
	if PlanetCfg.uses_towns(planet_id):  # [v7planet]
		return "start_yard" if hub_index == 0 else "ruin_block"
	var chosen: String = hub_prefab(planet_id, hub_index)  # [planet-looks] data/planets.json hubs[].prefab
	if chosen != "":
		return chosen
	return str(hubs[hub_index % hubs.size()]["id"])


## [planet-looks] The site a hub names in data/planets.json hubs[] ("prefab": "<site id>"), any
## kind (a "landmark" site can be a base too: the prefab fills in the standard anchors), or ""
## when the hub names none or a site the planet does not list (warned once by PlanetCfg.problems).
static func hub_prefab(planet_id: String, hub_index: int) -> String:
	var e: Dictionary = HubPlan.entry(planet_id, hub_index)
	var want: String = str(e.get("prefab", ""))
	if want == "" or find(planet_id, want).is_empty():
		return ""
	return want


## [planet-looks] What a planet's own site builder gets as its last argument (when its static
## build/place/build_async takes a Dictionary there): the hub's index, a per-hub seed, its name,
## its hubs[] entry ("hub", so one prefab can vary per base: "variant", "town", anything the
## planet's script reads), "water" (func(x, z) -> bool: a site-local point on a water cell) and
## "globe" ({terrain, grid, cells, xf, ...}) when the site stands on a globe.
static func site_opts(planet_id: String, sid: String, opts: Dictionary) -> Dictionary:
	var hub_i: int = int(opts.get("hub_index", 0))
	var out: Dictionary = {
		"seed": int(opts.get("seed", hash(sid) % 100000)) + hub_i * 7919,
		"hub_index": hub_i,
		"name": str(opts.get("name", "")),
		"planet": planet_id,
		"hub": HubPlan.entry(planet_id, hub_i),
	}
	for k: String in ["water", "globe", "flat"]:
		if opts.has(k):
			out[k] = opts[k]
	return out


## Wires prefab.builder / restyler for prefab.planet_id / prefab.site_id.
static func configure(p: SitePrefab, opts: Dictionary = {}) -> bool:
	var d: Dictionary = find(p.planet_id, p.site_id)
	if d.is_empty():
		push_warning("SiteBuilders: no site '%s' on '%s'" % [p.site_id, p.planet_id])
		return false
	p.kind = str(d.get("kind", "hub"))
	p.size_m = float(d.get("size_m", 90.0))
	p.clear_core_m = float(d.get("clear_core_m", 12.0))
	p.yard_frame = SitePrefab.yard_for(d)
	var sid: String = p.site_id
	match "towns" if PlanetCfg.uses_towns(p.planet_id) else "prefab":  # [v7planet] site_kit
		"towns":
			p.builder = func(parent: Node3D, st: int, r: float) -> Variant:
				return Later.of("res://planet/sites/verdance_site.gd").start(parent, sid, st, r, opts)  # [v6qa] no await here: SitePrefab waits on the site's `made`
			p.restyler = func(content: Node3D, st: int, r: float) -> bool:
				var vs: Node = _first(content, "VerdanceSite")
				if vs == null:
					return false
				vs.call("set_level", st)
				vs.set_restoration(r)
				return true
		_:
			var path: String = str(d.get("script", ""))
			if path == "" or not ResourceLoader.exists(path):
				push_warning("SiteBuilders: no script for '%s' on '%s'" % [sid, p.planet_id])
				return false
			# [O051] Compile the planet's site script inside the build, in a slice of its own:
			# a first load costs up to 330 ms (Rime) and used to land in the same frame as the
			# synchronous yard build that follows it.
			p.builder = func(parent: Node3D, st: int, r: float) -> void:
				await BuildBudget.check("site script")
				var scr: Script = load(path)
				await BuildBudget.check("site script")
				if not is_instance_valid(parent):
					return
				if _has_static(scr, "build_async"):  # [orbE] yields behind the loading screen (AnvilSites)
					if _static_argc(scr, "build_async") >= 5:  # [planet-looks] per-hub opts
						await scr.call("build_async", parent, sid, st, r, site_opts(p.planet_id, sid, opts))
					else:
						await scr.call("build_async", parent, sid, st, r)
					return
				_call_external(scr, parent, sid, st, r, site_opts(p.planet_id, sid, opts))
			p.restyler = func(content: Node3D, st: int, r: float) -> bool:
				for c: Node in content.get_children():
					if c.has_method("set_state"):  # TideSite / RimeHubSite: stage 0..2
						c.call("set_state", tide_stage(st), r)
						return true
				return false
	return true


## TideSite's stage (0 ruin, 1 restored, 2 futuristic) from a base level.
static func tide_stage(level: int) -> int:
	return 0 if level <= 1 else (1 if level <= 3 else 2)


## Calls the planet's static build/place with the argument order its signature uses.
static func _call_external(scr: Script, parent: Node3D, sid: String, st: int, r: float, opts: Dictionary) -> void:
	for m: Dictionary in scr.get_script_method_list():
		var nm: String = str(m.get("name", ""))
		if nm != "build" and nm != "place":
			continue
		var args: Array = m.get("args", [])
		if args.size() < 4:
			continue
		var first_string: bool = int((args[0] as Dictionary).get("type", TYPE_NIL)) == TYPE_STRING
		var stage_v: int = tide_stage(st) if nm == "place" else st
		var call_args: Array = [sid, parent, stage_v, r] if first_string else [parent, sid, stage_v, r]
		if args.size() >= 5 and int((args[4] as Dictionary).get("type", TYPE_NIL)) == TYPE_DICTIONARY:
			call_args.append(opts)  # [planet-looks] site_opts: seed, hub_index, hub, water, globe
		scr.callv(nm, call_args)
		return
	push_warning("SiteBuilders: %s has no static build/place(…4 args)" % scr.resource_path)


## [planet-looks] How many arguments a planet's static site function takes (0 when it has none).
static func _static_argc(scr: Script, fn: String) -> int:
	for m: Dictionary in scr.get_script_method_list():
		if str(m.get("name", "")) == fn:
			return (m.get("args", []) as Array).size()
	return 0


## [orbE] Whether a planet's site script has this static function.
static func _has_static(scr: Script, fn: String) -> bool:
	for m: Dictionary in scr.get_script_method_list():
		if str(m.get("name", "")) == fn:
			return true
	return false


static func _first(n: Node, cls_prefix: String) -> Node:
	for c: Node in n.get_children():
		if String(c.name).begins_with(cls_prefix):
			return c
	return null

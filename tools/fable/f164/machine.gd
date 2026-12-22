extends RefCounted
## F164. One computer with the full game and the demo installed, and any number of fake Steam
## accounts signing in on it. Each (account, app) pair has its own fake cloud, as on Steam.
##
## The folders are the game's: saves, saves_round (full game) and saves_demo, saves_demo_round
## (demo), under one scratch root. `launch` runs, on those folders, what a start of the game
## runs before the title appears, in the game's order (project.godot autoload order):
##   SaveManager._ready   migrate_to_profiles(round root), import_flat_tree(flat root, round root),
##                        and in the full game import_demo_tree for both trees   (real static functions)
##   SteamService.attach  adopt_legacy("p1_"), sync_dir for flat p1..p3, sync_dir for round p1..p3
##                        (real SteamCloud on the account's fake cloud)
## Every save written here carries where it was made (flags.origin), so `leaks()` can say which
## file ended up in a place it must never reach.

const FakeSteam := preload("res://tools/fable/f161/fake_steam.gd")
const Guard := preload("res://systems/fable/f164/account_guard.gd")

var root: String
var clouds: Dictionary = {}   # "acct/app" -> FakeSteam
var guard: bool = false
var t: float = 1796000000.0


func _init(p_root: String) -> void:
	root = p_root
	DirAccess.make_dir_recursive_absolute(root)


func cloud_of(acct: String, app: String) -> FakeSteam:
	var k: String = acct + "/" + app
	if not clouds.has(k):
		clouds[k] = FakeSteam.new()
	return clouds[k]


func flat_root(app: String) -> String:
	return root.path_join("saves" if app == "full" else "saves_demo")


func round_root(app: String) -> String:
	return flat_root(app) + SaveManager.ROUND_SUFFIX


static func save_of(origin: Dictionary, stamp: float) -> Dictionary:
	return {"version": 7.0, "flags": {"origin": origin.duplicate()}, "upgrades": {}, "stats": {}, "currencies": {}, "saved_unix": stamp}


func _may_sync(app: String, acct: String) -> bool:
	return not guard or Guard.may_sync(round_root(app), acct)


func launch(app: String, acct: String) -> Dictionary:
	t += 600.0
	SaveManager.migrate_to_profiles(round_root(app))
	SaveManager.import_flat_tree(flat_root(app), round_root(app))
	if app == "full" and (not guard or Guard.owner(round_root("demo")) in ["", acct]):
		SaveManager.import_demo_tree(flat_root("demo"), flat_root("full"))
		SaveManager.import_demo_tree(round_root("demo"), round_root("full"))
	var out: Dictionary = {}
	if not _may_sync(app, acct):
		return {"skipped": "another account owns these saves"}
	var cloud := SteamCloud.new(cloud_of(acct, app))
	out["adopted"] = cloud.adopt_legacy("p1_")
	for n: int in range(1, SaveManager.PROFILES + 1):
		out.merge(cloud.sync_dir(flat_root(app).path_join("p%d" % n), SteamCloud.profile_prefix(n, false)))
	for n: int in range(1, SaveManager.PROFILES + 1):
		var r: Dictionary = cloud.sync_dir(round_root(app).path_join("p%d" % n), SteamCloud.profile_prefix(n, true))
		for k: String in r:
			out["r_p%d_%s" % [n, k]] = r[k]
	return out


## A save in the game as it is now (the round tree), uploaded as SteamService.on_saved does.
func play(app: String, acct: String, profile: int, slot: int) -> void:
	t += 600.0
	var path: String = round_root(app).path_join("p%d" % profile).path_join("slot_%d.save" % slot)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	SaveManager.write_dict(path, save_of({"acct": acct, "app": app, "tree": "round", "profile": profile}, t))
	if _may_sync(app, acct):
		SteamCloud.new(cloud_of(acct, app)).push(path)


## A file put in the account's cloud by another computer of the same account (or an old build).
func other_pc(app: String, acct: String, cloud_name: String, tree: String, profile: int) -> void:
	t += 600.0
	var tmp: String = root.path_join("other_pc.tmp")
	SaveManager.write_dict(tmp, save_of({"acct": acct, "app": app, "tree": tree, "profile": profile}, t))
	cloud_of(acct, app).files[cloud_name] = FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(tmp)
	DirAccess.remove_absolute(tmp + ".bak")


## A file left on this computer by an old build: a flat save, with or without a profile folder.
func old_local(app: String, acct: String, profile: int, name: String) -> void:
	t += 600.0
	var dir: String = flat_root(app) if profile == 0 else flat_root(app).path_join("p%d" % profile)
	DirAccess.make_dir_recursive_absolute(dir)
	SaveManager.write_dict(dir.path_join(name), save_of({"acct": acct, "app": app, "tree": "legacy" if profile == 0 else "flat", "profile": maxi(profile, 1)}, t))


## Every save on the computer and in every cloud: [{where, acct, app, tree, profile, origin}].
func places() -> Array:
	var out: Array = []
	for app: String in ["full", "demo"]:
		for tree: Array in [["flat", flat_root(app)], ["round", round_root(app)]]:
			_scan_dir(out, app, tree[0], 0, tree[1])
			for n: int in range(1, SaveManager.PROFILES + 1):
				_scan_dir(out, app, tree[0], n, str(tree[1]).path_join("p%d" % n))
	for k: String in clouds:
		var acct: String = k.get_slice("/", 0)
		var app: String = k.get_slice("/", 1)
		for nm: String in (clouds[k] as FakeSteam).files:
			var tree: String = "legacy"
			var rest: String = nm
			if rest.begins_with(SteamCloud.ROUND_PREFIX):
				tree = "round"
				rest = rest.substr(SteamCloud.ROUND_PREFIX.length())
			var profile: int = 1
			if rest.begins_with("p") and rest.contains("_") and rest.get_slice("_", 0).substr(1).is_valid_int():
				profile = int(rest.get_slice("_", 0).substr(1))
				tree = "flat" if tree == "legacy" else tree
			out.append({"where": "cloud %s: %s" % [k, nm], "acct": acct, "app": app, "tree": tree, "profile": profile, "origin": _origin_of_bytes((clouds[k] as FakeSteam).files[nm])})
	return out


func _scan_dir(out: Array, app: String, tree: String, profile: int, dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for nm: String in DirAccess.get_files_at(dir):
		if nm.ends_with(".save") or nm.ends_with(".local_bak") or nm.ends_with(".bak"):
			var d: Dictionary = SaveManager.read_dict(dir.path_join(nm))
			out.append({"where": "disk %s" % dir.path_join(nm).trim_prefix(root), "acct": "", "app": app, "tree": "legacy" if (tree == "flat" and profile == 0) else tree,
				"profile": maxi(profile, 1), "origin": d.get("flags", {}).get("origin", {})})


func _origin_of_bytes(bytes: PackedByteArray) -> Dictionary:
	var tmp: String = root.path_join("probe.tmp")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	var d: Dictionary = SaveManager.read_dict(tmp)
	DirAccess.remove_absolute(tmp)
	return d.get("flags", {}).get("origin", {})


## Saves that sit where their origin must never reach, as sentences, with the rule broken:
##   account  a save made under one account in another account's cloud
##   app      a full-game save in the demo's folders or cloud, or a demo save in the full game's
##            anywhere but profile 1 (the one documented import)
##   profile  a save of profile n under profile m
##   tree     a round save in a flat place, or a flat/legacy save in a round place other than
##            its own profile (the one documented import), or a profile save back in a legacy name
func leaks() -> Dictionary:
	var out := {"account": [], "app": [], "profile": [], "tree": []}
	for p: Dictionary in places():
		var o: Dictionary = p["origin"]
		if o.is_empty():
			continue
		var line: String = "%s holds a save made as %s/%s/%s/p%d" % [p["where"], o["acct"], o["app"], o["tree"], int(o["profile"])]
		if str(p["acct"]) != "" and str(o["acct"]) != str(p["acct"]):
			out["account"].append(line)
		if str(o["app"]) != str(p["app"]) and not (str(o["app"]) == "demo" and str(p["app"]) == "full" and int(p["profile"]) == 1):
			out["app"].append(line)
		if int(o["profile"]) != int(p["profile"]):
			out["profile"].append(line)
		var ot: String = o["tree"]
		var pt: String = p["tree"]
		var tree_ok: bool = ot == pt or (ot == "legacy" and pt in ["flat", "round"]) or (ot == "flat" and pt == "round")
		if not tree_ok:
			out["tree"].append(line)
	return out


static func count(l: Dictionary) -> int:
	var n: int = 0
	for k: String in l:
		n += (l[k] as Array).size()
	return n


## Bytes of every file on disk and in every cloud, for "nothing changed" comparisons.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	_walk(root, out)
	for k: String in clouds:
		for nm: String in (clouds[k] as FakeSteam).files:
			out["cloud %s: %s" % [k, nm]] = (clouds[k] as FakeSteam).files[nm]
	return out


func _walk(dir: String, out: Dictionary) -> void:
	for f: String in DirAccess.get_files_at(dir):
		out[dir.path_join(f).trim_prefix(root)] = FileAccess.get_file_as_bytes(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)

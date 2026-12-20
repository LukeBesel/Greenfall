extends GutTest
## C256-C260 (docs/claude2/C256.md) · Combined crash replay.
## One harness, production calls only (SaveManager, CradleMode, Homeward, SteamCloud), real
## compressed save files in a private dev save folder. No scene is built.
##
## Every scenario returns a verdict string instead of asserting, so the same code can be replayed
## under many fix combinations and the verdict tables compared:
##   ok...      the wallet ledger is one legal history (exact or a consistent rollback)
##   DUP...     more money, Parts or drive than any legal history (duplication)
##   LOSS...    less than the oldest legal history (paid but not owned, wallet zeroed)
##   BLOCKED... a planet or Continue cannot be reached (softlock)
##   MIX...     two histories mixed without a net gain
##
## Modes (environment):
##   (none)                 the tree as it is, label C256_LABEL (default "base")
##   C256_VARIANTS=<dir>    DISPOSABLE COPIES ONLY (path must contain /tmp/): for each name in
##                          C256_CONFIGS (comma list) the five save-path scripts are replaced by
##                          <dir>/<name>/<file> and reloaded in this process, then every scenario
##                          runs. tools/claude2/c256/variants.sh builds the directory.
##   C256_OUT=<file>        also write the verdict table there (tab separated).
##   C256_ONLY=<prefix>     run only scenarios whose name starts with the prefix.
##
## tools/claude2/c256/expected/<label>.tsv pins the table of a label (regression check).
## test_acceptance_no_wallet_violation allows only the pinned residual rows of the label (green on
## the pinned base); C256_STRICT=1 demands zero violations and fails wherever residuals remain.
##   C256_LABEL=<name>      which pinned table to compare with: base, combined, combined_boot.

const STATE: Array = ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const HOT_FILES: Array = ["systems/homeward.gd", "systems/profile_slots.gd", "systems/cradle_mode.gd",
	"steam/steam_cloud.gd", "autoload/SaveManager.gd"]
const EPS: float = 0.5
const P0: float = 37.0
const C_EXTRA: float = 100.0
const EARN_P: float = 11.0
const EARN_C: float = 500.0
const FAULTS: Array = ["slot_torn", "slot_tmp", "slot_lost", "prof_lost", "prof_torn"]
const ENTRIES: Array = ["continue", "picker", "boot"]

var _state: Dictionary = {}
var _previous: Array = []
var _dirs: Array = []
var _rows: Array = []
var _cfg: String = "base"
var _only: String = ""
var _cloud: FakeCloud = null


class FakeCloud:
	extends Object
	var files: Dictionary = {}
	func isCloudEnabledForAccount() -> bool: return true
	func isCloudEnabledForApp() -> bool: return true
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		files[n] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(n)
	func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
	func fileDelete(n: String) -> bool: return files.erase(n)
	func getFileCount() -> int: return files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}


# --- fixture ------------------------------------------------------------------------------------

func before_all() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override,
		SaveManager.enabled]
	_only = OS.get_environment("C256_ONLY")


func after_all() -> void:
	_restore_globals()


func _restore_globals() -> void:
	SaveManager.finish_write()
	for d: String in _dirs:
		SaveManager.dev_dir = d
		_wipe(SaveManager.root_dir())
	_dirs.clear()
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	SaveManager.enabled = _previous[9]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## A private save tree for one machine. Returns the profile's save folder.
func _use(tag: String) -> String:
	SaveManager.finish_write()
	SaveManager.dev_dir = "c2_256_%s_%d" % [tag, OS.get_process_id()]
	if not _dirs.has(SaveManager.dev_dir):
		_dirs.append(SaveManager.dev_dir)
	SaveManager.enabled = true
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	SaveManager.set_profile(1)
	return SaveManager.save_dir()


func _fresh(tag: String) -> String:
	SaveManager.finish_write()
	SaveManager.dev_dir = "c2_256_%s_%d" % [tag, OS.get_process_id()]
	_wipe(SaveManager.root_dir())
	var dir: String = _use(tag)
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_relaunch()
	return dir


func _relaunch() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _add(id: String, amount: float) -> void:
	GameState.add_currency(id, BigNum.from_float(amount))


func _snap() -> Dictionary:
	return {"planet": Homeward.current_planet(), "drive": Homeward.drive(), "cubes": _cubes(), "parts": _parts()}


func _garbage(path: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("not a save")
	f.close()


func _empty(path: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(PackedByteArray())
	f.close()


func _dir_bytes(dir: String) -> Dictionary:
	var out: Dictionary = {}
	if DirAccess.dir_exists_absolute(dir):
		for nm: String in DirAccess.get_files_at(dir):
			out[nm] = FileAccess.get_file_as_bytes(dir.path_join(nm))
	return out


func _dir_restore(dir: String, snap: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for nm: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nm))
	for nm: String in snap:
		_put(dir.path_join(nm), snap[nm])


func _put(path: String, bytes: PackedByteArray) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## Put file `nm` (and its .bak) back to what `snap` holds; delete what it does not hold.
func _file_back(dir: String, nm: String, snap: Dictionary) -> void:
	for ext: String in ["", ".bak", ".tmp"]:
		var path: String = dir.path_join(nm + ext)
		if snap.has(nm + ext):
			_put(path, snap[nm + ext])
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Same save, another saved_unix, the .bak next to it untouched.
func _restamp(path: String, t: float) -> void:
	var d: Dictionary = SaveManager.read_dict(path)
	d["saved_unix"] = t
	var side: String = path + ".restamp"
	SaveManager.write_dict(side, d)
	DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(side, path)


func _row(scenario: String, verdict: String, detail: String = "") -> void:
	_rows.append([_cfg, scenario, verdict, detail])
	gut.p("[c2-256]\t%s\t%s\t%s\t%s" % [_cfg, scenario, verdict, detail])


func _want(name: String) -> bool:
	return _only == "" or name.begins_with(_only)


func _quiet() -> void:
	for e: Variant in get_errors():
		e.handled = true


# --- C257 · single counterexamples (seeds: O135 C, O029 F2, O011 C01, O114 / O120 C02) -----------

## O135 C: an autosave, the Mk V payment, then the newest slot file is damaged and the backup loads.
## `legacy` strips the receipt O135 adds to the profile (a purchase made by a build without it).
func sc_bak_refund(legacy: bool) -> void:
	var dir: String = _fresh("bak")
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	_add("cubes", float(cost["cubes"]) + C_EXTRA)
	_add("parts", float(cost["parts"]) + P0)
	var ok: bool = SaveManager.save_game(false) and Homeward.buy_drive()
	var paid_c: float = _cubes()
	var paid_p: float = _parts()
	if legacy:
		var p: Dictionary = SaveManager.read_dict(CradleMode.profile_path())
		p.erase("paid_drive")
		SaveManager.write_dict(CradleMode.profile_path(), p)
	_garbage(SaveManager.slot_path())
	_relaunch()
	var loaded: bool = SaveManager.load_game()
	var v: String = "ok"
	if not ok or not loaded:
		v = "BLOCKED-setup(%s,%s)" % [ok, loaded]
	elif Homeward.drive() >= 5 and (_cubes() > paid_c + EPS or _parts() > paid_p + EPS):
		v = "DUP-drive-kept-price-back"
	elif _cubes() < paid_c - EPS or _parts() < paid_p - EPS:
		v = "LOSS-charged-twice"
	_row("bak_refund" + ("_legacy" if legacy else ""), v, "drive %d cubes %+.0f parts %+.0f vs paid" % [Homeward.drive(), _cubes() - paid_c, _parts() - paid_p])
	# A second load of the settled world must not charge again.
	if loaded and SaveManager.save_game(false):
		_relaunch()
		var again: bool = SaveManager.load_game()
		var c2: float = _cubes()
		_row("bak_refund" + ("_legacy" if legacy else "") + "_reload", "ok" if again and c2 >= paid_c - EPS else "LOSS-charged-again",
			"cubes %+.0f vs paid" % (c2 - paid_c))


## O029 F2: first landing cut before its checkpoint, Continue, a 30-Part purchase whose profile
## write is lost, then the title's world picker on the interrupted planet.
func sc_picker_stale() -> void:
	_fresh("pick")
	_add("parts", P0)
	var ok: bool = SaveManager.save_game(false) and Homeward.travel_to_planet(1, null)
	_relaunch()
	ok = ok and not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()
	ok = ok and GameState.spend("parts", BigNum.from_float(30.0))
	GameState.upgrades["c256_bought"] = 1
	var before: Dictionary = SaveManager.read_dict(CradleMode.profile_path())
	ok = ok and SaveManager.save_game(false)
	SaveManager.write_dict(CradleMode.profile_path(), before)
	_relaunch()
	var picked: bool = CradleMode.select_world(Homeward.world_of(1))
	var kit: float = float(Homeward.arrival_kit(1)["parts"])
	var got: float = _parts()
	var v: String = "ok"
	if not ok or not picked:
		v = "BLOCKED-setup(%s,%s)" % [ok, picked]
	elif got > P0 - 30.0 + kit + 0.001:
		v = "DUP-parts%+.0f" % (got - (P0 - 30.0 + kit))
	elif got < P0 - 30.0 + kit - 0.001:
		v = "LOSS-parts%+.0f" % (got - (P0 - 30.0 + kit))
	_row("picker_stale", v, "Ochre lands with %.0f Parts, want %.0f" % [got, P0 - 30.0 + kit])


## O011 C01: the arrival's first write stops before its rename (an empty slot_1.save.tmp).
func sc_cut_arrival() -> void:
	_fresh("cut")
	_add("parts", P0)
	var ok: bool = SaveManager.save_game(false) and Homeward.travel_to_planet(1, null)
	_empty(SaveManager.slot_path(1) + ".tmp")
	_relaunch()
	ok = ok and not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()
	ok = ok and Homeward.current_planet() == 0 and SaveManager.save_game(false)
	var kit: float = float(Homeward.arrival_kit(1)["parts"])
	var flew: bool = Homeward.travel_to_planet(1, null)
	var v: String = "ok"
	if not ok:
		v = "BLOCKED-setup"
	elif not flew or Homeward.current_planet() != 1:
		v = "BLOCKED-planet-refused"
	elif absf(_parts() - (P0 + kit)) > 0.001:
		v = ("DUP" if _parts() > P0 + kit else "LOSS") + "-parts%+.0f" % (_parts() - (P0 + kit))
	_row("cut_arrival", v, "flew %s parts %.0f want %.0f" % [flew, _parts(), P0 + kit])


func _cloud_continue(tag: String) -> bool:
	_use(tag)
	CradleMode.load_profile()
	CradleMode.apply_current()
	GameState.new_game()
	return SaveManager.load_game()


func _push_all(tag: String, prefix: String) -> void:
	var dir: String = _use(tag)
	var c: SteamCloud = SteamCloud.new(_cloud)
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".save"):
			c.push(dir.path_join(f), prefix + f)


## Two machines, one profile (O114 / O120 C02 timeline). t=100 ancestor on both; A pays for Mk V
## at t=200 and plays to t=300 (uploaded); B, offline, saves its slot at `b_slot_t` and (when
## b_prof_t > 0) its profile at b_prof_t; B comes online and syncs; optionally B's newest slot file
## is then damaged (`damage`) so the backup loads.
func sc_cloud(name: String, b_slot_t: float, b_prof_t: float, damage: bool) -> void:
	var cubes0: float = 2000000.0
	var parts0: float = 400.0
	var prefix: String = SteamCloud.profile_prefix(1, true)
	SteamService.detach()
	_cloud = FakeCloud.new()
	for m: String in ["A", "B"]:
		SaveManager.dev_dir = "c2_256_%s_%d" % [m, OS.get_process_id()]
		_wipe(SaveManager.root_dir())
	var da: String = _use("A")
	SaveManager.slot = 0
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.apply_current()
	GameState.from_dict({})
	GameState.currencies["cubes"] = BigNum.from_float(cubes0)
	GameState.currencies["parts"] = BigNum.from_float(parts0)
	var ok: bool = SaveManager.save_game(false) and CradleMode.save_profile()
	for f: String in ["slot_0.save", "profile.save"]:
		_restamp(da.path_join(f), 100.0)
		DirAccess.remove_absolute(da.path_join(f) + ".bak")
	var db: String = _use("B")
	for f: String in ["slot_0.save", "profile.save"]:
		DirAccess.copy_absolute(da.path_join(f), db.path_join(f))
	_push_all("A", prefix)
	# A pays (world pays, profile owns the drive), then plays on.
	ok = ok and _cloud_continue("A")
	var nd: Dictionary = Homeward.next_drive()
	var price_c: float = float(nd["cost"]["cubes"])
	var price_p: float = float(nd["cost"]["parts"])
	Homeward.hud_override = Homeward.leave_pct(0)
	ok = ok and Homeward.buy_drive()
	for f: String in ["slot_0.save", "profile.save"]:
		_restamp(da.path_join(f), 200.0)
	ok = ok and _cloud_continue("A")
	_add("cubes", 10000.0)
	ok = ok and SaveManager.save_game(false)
	_restamp(da.path_join("slot_0.save"), 300.0)
	_restamp(da.path_join("profile.save"), 200.0)
	_push_all("A", prefix)
	ok = ok and _cloud_continue("A")
	var a_end: Dictionary = _snap()
	# B plays offline: two saves, so B's own older save sits in slot_0.save.bak.
	ok = ok and _cloud_continue("B")
	_add("cubes", 1000.0)
	ok = ok and SaveManager.save_game(false)
	var b_mid: Dictionary = _snap()
	_add("cubes", 499000.0)
	ok = ok and SaveManager.save_game(false)
	_restamp(db.path_join("slot_0.save"), b_slot_t)
	if b_prof_t > 0.0:
		CradleMode.profile["name"] = "Bee"
		ok = ok and CradleMode.save_profile()
		_restamp(db.path_join("profile.save"), b_prof_t)
	else:
		_restamp(db.path_join("profile.save"), 100.0)
	ok = ok and _cloud_continue("B")
	var b_end: Dictionary = _snap()
	# B comes online.
	var res: Dictionary = SteamCloud.new(_cloud).sync_dir(_use("B"), prefix)
	if damage and FileAccess.file_exists(db.path_join("slot_0.save")):
		_garbage(db.path_join("slot_0.save"))
	var loaded: bool = _cloud_continue("B")
	var b: Dictionary = _snap()
	var v: String = "ok"
	var paid: bool = b_end["cubes"] - b["cubes"] > price_c - 600000.0 or a_end["cubes"] + EPS >= b["cubes"]
	if not ok:
		v = "BLOCKED-setup"
	elif not loaded:
		v = "LOSS-world-unreadable"
		var again: Dictionary = SteamCloud.new(_cloud).sync_dir(_use("B"), prefix)
		if _cloud_continue("B"):
			v = "ok-after-second-sync" if _same(_snap(), a_end) or _same(_snap(), b_end) else "MIX-after-second-sync"
		v += "(%d files)" % again.size()
	elif _same(b, a_end):
		v = "ok-A-history"
	elif _same(b, b_end):
		v = "ok-B-history"
	elif _same(b, b_mid):
		v = "ok-B-earlier-history"
	elif _settled(b, b_end, price_c, price_p) or _settled(b, b_mid, price_c, price_p):
		v = "ok-drive-settled-on-B"  # B's own world paid the full price for the drive it now owns
	elif int(b["drive"]) >= 5 and float(b["cubes"]) > float(a_end["cubes"]) + price_c * 0.5:
		v = "DUP-drive-and-its-price"
	elif int(b["drive"]) >= 5:
		v = "MIX-drive-paid-again" if paid else "MIX"
	elif float(b["cubes"]) < float(b_end["cubes"]) - price_c * 0.5:
		v = "LOSS-paid-no-drive"
	else:
		v = "MIX"
	_row(name, v, "sync %s | B: drive %d cubes %.0f parts %.0f | A end %.0f/%.0f | B end %.0f/%.0f" % [str(res), int(b["drive"]),
		float(b["cubes"]), float(b["parts"]), float(a_end["cubes"]), float(a_end["parts"]), float(b_end["cubes"]), float(b_end["parts"])])
	_cloud.free()
	_cloud = null


func _settled(got: Dictionary, from: Dictionary, price_c: float, price_p: float) -> bool:
	return int(got["drive"]) >= 5 and int(from["drive"]) < 5 and absf(float(got["cubes"]) - (float(from["cubes"]) - price_c)) < EPS \
		and absf(float(got["parts"]) - (float(from["parts"]) - price_p)) < EPS


func _same(a: Dictionary, b: Dictionary) -> bool:
	return int(a["drive"]) == int(b["drive"]) and absf(float(a["cubes"]) - float(b["cubes"])) < EPS \
		and absf(float(a["parts"]) - float(b["parts"])) < EPS


## O135 x O029: the drive is paid, the backup loads (fault 1), then a first landing is cut and a
## purchase loses its profile write (fault 2), then the world picker opens the planet.
func sc_bak_then_picker() -> void:
	_fresh("bp")
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	_add("cubes", float(cost["cubes"]) + C_EXTRA)
	_add("parts", float(cost["parts"]) + P0)
	var ok: bool = SaveManager.save_game(false) and Homeward.buy_drive()
	_garbage(SaveManager.slot_path())
	_relaunch()
	ok = ok and SaveManager.load_game()
	var flags: Array = []
	if _cubes() > C_EXTRA + EPS or _parts() > P0 + EPS:
		flags.append("DUP-drive-refund")
	var p1: float = _parts()
	ok = ok and SaveManager.save_game(false) and Homeward.travel_to_planet(1, null)
	_relaunch()
	ok = ok and not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()
	ok = ok and GameState.spend("parts", BigNum.from_float(30.0))
	GameState.upgrades["c256_bought"] = 1
	var before: Dictionary = SaveManager.read_dict(CradleMode.profile_path())
	ok = ok and SaveManager.save_game(false)
	SaveManager.write_dict(CradleMode.profile_path(), before)
	_relaunch()
	var picked: bool = CradleMode.select_world(Homeward.world_of(1))
	var kit: float = float(Homeward.arrival_kit(1)["parts"])
	var want: float = p1 - 30.0 + kit
	if _parts() > want + 0.001:
		flags.append("DUP-picker-parts%+.0f" % (_parts() - want))
	elif _parts() < want - 0.001:
		flags.append("LOSS-picker-parts%+.0f" % (_parts() - want))
	var back: bool = SaveManager.save_game(false) and Homeward.travel_to_planet(0, null)
	if back and int(GameState.upgrades.get("c256_bought", 0)) != 1:
		flags.append("LOSS-purchase")
	if back and Homeward.drive() < 5:
		flags.append("LOSS-drive")
	var v: String = "ok" if flags.is_empty() else "+".join(flags)
	if not ok or not picked or not back:
		v = "BLOCKED(%s,%s,%s)" % [ok, picked, back]
	_row("bak_then_picker", v, "Verdance cubes %.0f (paid = %.0f) parts %.0f drive %d" % [_cubes(), C_EXTRA, _parts(), Homeward.drive()])


# --- C258 · version rollbacks on copied fixtures --------------------------------------------------

var _fm_cps: Array = []
var _fm_led: Array = []
var _fm_cost: Dictionary = {}
var _fm_dir: String = ""


## The shared timeline. Checkpoint j (1..5) is the save folder's bytes after:
## 1 Verdance funded and saved, 2 Mk V bought, 3 take-off for Ochre (profile points at it, no
## Ochre save yet), 4 Ochre's arrival checkpoint, 5 Ochre played on (+11 Parts, +500 cubes).
##
## `age` > 0 turns checkpoint 1 into a genuine older save before anything else happens: the file is
## rewritten as save version `age` (6: 40 seeds, worth 1000 cubes at the save rate; 3 and below:
## also three held robot part items worth their Parts value, and no Parts receipt), its backup is
## removed, and production loads it (SaveManager.migrate). The ledger is the same as age 0, so from
## checkpoint 2 on the folder is mixed: a current slot_0.save next to an old-version slot_0.save.bak.
func _timeline(age: int = 0) -> bool:
	_fm_dir = _fresh("fm%d" % age)
	_fm_cps = [{}]
	_fm_led = [{}]
	Homeward.hud_override = Homeward.leave_pct(0)
	_fm_cost = Homeward.next_drive()["cost"]
	var kit: Dictionary = Homeward.arrival_kit(1)
	var pc: float = float(_fm_cost["cubes"])
	var pp: float = float(_fm_cost["parts"])
	_add("cubes", pc + C_EXTRA)
	_add("parts", pp + P0)
	var ok: bool = SaveManager.save_game(false)
	if age > 0 and ok:
		var items: Array = [{"type": "arm", "rarity": 0}, {"type": "eye", "rarity": 1}, {"type": "core", "rarity": 2}]
		var worth: float = RobotParts.items_value(items)
		_edit_file(SaveManager.slot_path(), func(d: Dictionary) -> void:
			d["version"] = age
			var cur: Dictionary = d["currencies"]
			cur["seeds"] = BigNum.from_float(40.0).serialize()
			cur["cubes"] = BigNum.from_float(pc + C_EXTRA - 40.0 * Currencies.rate("seeds", true)).serialize()
			if age <= 3:
				cur["parts"] = BigNum.from_float(pp + P0 - worth).serialize()
				d["parts"] = items
				d.erase("campaign_parts"))
		DirAccess.remove_absolute(SaveManager.slot_path() + SaveManager.BACKUP_EXT)
		_relaunch()
		ok = SaveManager.load_game() and absf(_cubes() - (pc + C_EXTRA)) < EPS and absf(_parts() - (pp + P0)) < 0.001
		if not ok:
			_row("age%d_setup" % age, "BLOCKED-migration-ledger", "cubes %.0f want %.0f parts %.0f want %.0f" % [_cubes(), pc + C_EXTRA, _parts(), pp + P0])
		Homeward.hud_override = Homeward.leave_pct(0)
	_fm_cps.append(_dir_bytes(_fm_dir))
	_fm_led.append({"drive": 0, "vc": pc + C_EXTRA, "parts": pp + P0, "landed": false, "oc": 0.0})
	ok = ok and Homeward.buy_drive()
	_fm_cps.append(_dir_bytes(_fm_dir))
	_fm_led.append({"drive": 5, "vc": C_EXTRA, "parts": P0, "landed": false, "oc": 0.0})
	ok = ok and Homeward.travel_to_planet(1, null)
	_fm_cps.append(_dir_bytes(_fm_dir))
	_fm_led.append({"drive": 5, "vc": C_EXTRA, "parts": P0, "landed": false, "oc": 0.0})
	ok = ok and SaveManager.save_game(false)
	_fm_cps.append(_dir_bytes(_fm_dir))
	_fm_led.append({"drive": 5, "vc": C_EXTRA, "parts": P0 + float(kit["parts"]), "landed": true, "oc": float(kit["cubes"])})
	_add("parts", EARN_P)
	_add("cubes", EARN_C)
	ok = ok and SaveManager.save_game(false)
	_fm_cps.append(_dir_bytes(_fm_dir))
	_fm_led.append({"drive": 5, "vc": C_EXTRA, "parts": P0 + float(kit["parts"]) + EARN_P, "landed": true, "oc": float(kit["cubes"]) + EARN_C})
	return ok


## Resume through one entry point. Returns "" or why nothing could be resumed.
func _resume(entry: String) -> String:
	if entry == "boot":
		SaveManager.finish_write()
		CradleMode.profile = {}
		SaveManager.profile_slot = SaveManager.read_profile_choice()
		GameState.new_game()
		CradleMode.boot()
		SaveManager.load_game()  # the slice: load the slot, else build from the state as it is
		return ""
	_relaunch()
	if entry == "picker":
		var wi: int = Homeward.world_of(1)
		if wi >= 0 and CradleMode.select_world(wi):
			if SaveManager.has_save() and not SaveManager.load_game():
				return "picker-load-failed"
			return ""
	if CradleMode.read_continue_save().is_empty():
		return "no-continue"
	if not SaveManager.load_game():
		return "continue-load-failed"
	return ""


## Play on after a resume: save, visit the other planet and come back. Returns the ledger seen.
func _follow() -> Dictionary:
	var out: Dictionary = {"blocked": "", "vc": -1.0, "oc": -1.0}
	var here: int = Homeward.current_planet()
	if here != 0 and here != 1:
		out["blocked"] = "planet%d" % here
		return out
	if not SaveManager.save_game(false):
		out["blocked"] = "save"
		return out
	out["vc" if here == 0 else "oc"] = _cubes()
	if not Homeward.travel_to_planet(1 - here, null):
		out["blocked"] = "fly%d" % (1 - here)
		return out
	if not SaveManager.save_game(false):
		out["blocked"] = "save2"
		return out
	out["vc" if here == 1 else "oc"] = _cubes()
	if not Homeward.travel_to_planet(here, null):
		out["blocked"] = "flyback%d" % here
		return out
	var again: float = _cubes()
	if absf(again - float(out["vc" if here == 0 else "oc"])) > EPS:
		out["blocked"] = "world-money-changed-on-return%+.0f" % (again - float(out["vc" if here == 0 else "oc"]))
	out["drive"] = Homeward.drive()
	out["parts"] = _parts()
	return out


## The verdict of a final ledger after crash point k (legal histories: checkpoints 1..k).
func _judge(k: int, f: Dictionary) -> String:
	if str(f["blocked"]) != "":
		return "BLOCKED-" + str(f["blocked"])
	var kit: Dictionary = Homeward.arrival_kit(1)
	var pc: float = float(_fm_cost["cubes"])
	var pp: float = float(_fm_cost["parts"])
	var has_drive: bool = int(f["drive"]) >= 5
	var qc: float = float(f["vc"]) + (pc if has_drive else 0.0) - (pc + C_EXTRA)
	var qp: float = float(f["parts"]) + (pp if has_drive else 0.0) - float(kit["parts"]) - (pp + P0)
	var qo: float = float(f["oc"]) - float(kit["cubes"])
	var top_p: float = EARN_P if k >= 5 else 0.0
	var top_o: float = EARN_C if k >= 5 else 0.0
	var flags: Array = []
	if qc > EPS:
		flags.append("DUP-cubes%+.0f" % qc)
	elif qc < -EPS:
		flags.append("LOSS-cubes%+.0f" % qc)
	if qp > top_p + 0.001:
		flags.append("DUP-parts%+.0f" % (qp - top_p))
	elif qp < -0.001:
		flags.append("LOSS-parts%+.0f" % qp)
	if qo > top_o + EPS:
		flags.append("DUP-ochre-cubes%+.0f" % (qo - top_o))
	elif qo < -EPS:
		flags.append("LOSS-ochre-cubes%+.0f" % qo)
	if not flags.is_empty():
		return "+".join(flags)
	# Which checkpoint is this? (after the round trip Ochre is always landed)
	for j: int in range(k, 0, -1):
		var l: Dictionary = _fm_led[j]
		var want_p: float = float(l["parts"]) + (0.0 if bool(l["landed"]) else float(kit["parts"]))
		var want_o: float = float(l["oc"]) if bool(l["landed"]) else float(kit["cubes"])
		if int(f["drive"]) == int(l["drive"]) and absf(float(f["vc"]) - float(l["vc"])) < EPS \
				and absf(float(f["parts"]) - want_p) < 0.001 and absf(float(f["oc"]) - want_o) < EPS:
			return "ok-cp%d" % j
	return "MIX-conserved"


## Rewrites one save file of the fixture through `edit` (a Callable on its dictionary).
func _edit_file(path: String, edit: Callable) -> void:
	var d: Dictionary = SaveManager.read_dict(path)
	edit.call(d)
	var side: String = path + ".edit"
	SaveManager.write_dict(side, d)
	DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(side, path)


## A newer build (version +1, with a field this build does not know) wrote some of the files, then
## the player went back to this build. `age` is the version of the oldest file of the timeline, so
## age 3 and 6 mix three save versions in one folder. Each case: checkpoint, slot_0 version, slot_1
## version, extra fault. (A slot marked "older" here is only relabelled; the genuine old files are
## the backups the aged timeline leaves.)
func sc_versions(age: int = 0) -> void:
	if not _timeline(age):
		_row("ver%d_setup" % age, "BLOCKED-setup")
		return
	var cur: int = GameState.SAVE_VERSION
	var cases: Array = [
		["newer_ochre", 5, cur, cur + 1, ""],
		["newer_verdance", 5, cur + 1, cur, ""],
		["newer_both", 5, cur + 1, cur + 1, ""],
		["relabel_older_verdance", 5, cur - 1, cur, ""],
		["relabel_old_new", 5, cur - 1, cur + 1, ""],
		["newer_ochre_torn", 5, cur, cur + 1, "slot_torn"],
		["newer_verdance_prof_lost", 5, cur + 1, cur, "prof_lost"],
		["relabel_old_new_prof_torn", 5, cur - 1, cur + 1, "prof_torn"],
		["newer_profile", 5, cur, cur, "newer_profile"],
		["newer_paid", 2, cur + 1, cur, ""],
		["newer_paid_torn", 2, cur + 1, cur, "slot_torn"],
		["newer_paid_prof_lost", 2, cur + 1, cur, "prof_lost"],
		["newer_takeoff_torn", 3, cur + 1, cur, "slot_torn"],
	]
	for c0: Array in cases:
		var k: int = int(c0[1])
		var c: Array = ["ver%d_%s" % [age, c0[0]], c0[2], c0[3], c0[4]]
		for entry: String in ENTRIES:
			_dir_restore(_fm_dir, _fm_cps[k])
			var vers: Array = [int(c[1]), int(c[2])]
			for s: int in 2:
				var v: int = vers[s]
				if v != cur and FileAccess.file_exists(_fm_dir.path_join("slot_%d.save" % s)):
					_edit_file(_fm_dir.path_join("slot_%d.save" % s), func(d: Dictionary) -> void:
						d["version"] = v
						if v > cur:
							d["c256_from_the_future"] = {"keep": 1})
			var copies: Dictionary = {}
			for s: int in 2:
				if int(vers[s]) > cur and FileAccess.file_exists(_fm_dir.path_join("slot_%d.save" % s)):
					copies[s] = FileAccess.get_file_as_bytes(_fm_dir.path_join("slot_%d.save" % s))
			if str(c[3]) == "newer_profile":
				_edit_file(_fm_dir.path_join("profile.save"), func(d: Dictionary) -> void:
					d["version"] = int(d.get("version", 1)) + 1
					d["c256_from_the_future"] = {"keep": 1})
			elif str(c[3]) != "":
				_fault(str(c[3]), k)
			var why: String = _resume(entry)
			var verdict: String = "BLOCKED-" + why
			var f: Dictionary = {}
			if why == "":
				f = _follow()
				verdict = _judge(k, f)
			# The newer file must stay next to the slot, byte for byte, once that slot was loaded.
			var kept: Array = []
			for s: int in copies:
				var side: String = _fm_dir.path_join("slot_%d.save.v%d" % [s, int(vers[s])])
				if not FileAccess.file_exists(side):
					kept.append("slot_%d: no .v%d copy" % [s, int(vers[s])])
				elif FileAccess.get_file_as_bytes(side) != copies[s]:
					kept.append("slot_%d: .v%d copy differs" % [s, int(vers[s])])
			if verdict.begins_with("ok") and not kept.is_empty() and str(c[3]) == "":
				verdict = "LOSS-newer-save-not-kept"
			_row("%s/%s" % [c[0], entry], verdict, "%s %s" % [str(f), ", ".join(kept)])
	_quiet()


# --- C259 · two consecutive faults, three resume entry points ------------------------------------

## One file-level fault on the save folder at crash point k (the folder holds checkpoint k).
func _fault(kind: String, k: int) -> void:
	var prev: Dictionary = _fm_cps[k - 1]
	var slot: int = 0 if k <= 3 else 1
	match kind:
		"slot_torn":  # the newest slot file is damaged
			_garbage(_fm_dir.path_join("slot_%d.save" % slot))
		"slot_tmp":  # the last slot write stopped before its rename
			var s: int = 1 if k == 3 else slot
			_file_back(_fm_dir, "slot_%d.save" % s, prev)
			_empty(_fm_dir.path_join("slot_%d.save.tmp" % s))
		"slot_lost":  # the last slot write never happened
			_file_back(_fm_dir, "slot_%d.save" % slot, prev)
		"prof_lost":  # the last profile write never happened
			_file_back(_fm_dir, "profile.save", prev)
		"prof_torn":  # the newest profile file is damaged
			_garbage(_fm_dir.path_join("profile.save"))


func sc_fault_matrix(age: int = 0) -> void:
	var tag: String = "fm" if age == 0 else "fm%d" % age
	if not _timeline(age):
		_row(tag + "_setup", "BLOCKED-setup")
		return
	var counts: Dictionary = {}
	var bad: int = 0
	var runs: int = 0
	var lines: PackedStringArray = PackedStringArray()
	for k: int in range(2, 6):
		var combos: Array = [[]]
		for a: String in FAULTS:
			combos.append([a])
			for b: String in FAULTS:
				if a != b:
					combos.append([a, b])
		for combo: Array in combos:
			for entry: String in ENTRIES:
				_dir_restore(_fm_dir, _fm_cps[k])
				for kind: String in combo:
					_fault(kind, k)
				var why: String = _resume(entry)
				var verdict: String = "BLOCKED-" + why
				if why == "":
					verdict = _judge(k, _follow())
				runs += 1
				var cls: String = verdict.get_slice("-", 0)
				counts["%s/%s" % [entry, cls]] = int(counts.get("%s/%s" % [entry, cls], 0)) + 1
				var name: String = "%s/cp%d/%s/%s" % [tag, k, "+".join(combo) if not combo.is_empty() else "none", entry]
				lines.append("%s=%s" % [name, verdict])
				if not verdict.begins_with("ok"):
					bad += 1
					_row(name, verdict)
	var keys: Array = counts.keys()
	keys.sort()
	var summary: PackedStringArray = PackedStringArray()
	for key: String in keys:
		summary.append("%s %d" % [key, int(counts[key])])
	_row(tag + "_summary", "ok" if bad == 0 else "VIOLATIONS-%d" % bad, "runs %d | %s | table hash %s" % [runs, ", ".join(summary), "\n".join(lines).md5_text().substr(0, 12)])
	_quiet()


## The Mk V purchase has two real crash points between its three writes (Homeward._pay_drive):
## 2a the profile holds the pending token, the slot is not paid yet; 2b the slot is paid, the profile
## still holds only the token. Both are rebuilt here from checkpoints 1 and 2 (forced state: the
## token is copied from the paid slot into the older profile), then one optional second fault.
func sc_purchase_points() -> void:
	if not _timeline(0):
		_row("buy_setup", "BLOCKED-setup")
		return
	var token: Variant = (SaveManager.read_world(_fm_dir.path_join("slot_0.save")).get("flags", {}) as Dictionary).get("drive_payment")
	_dir_restore(_fm_dir, _fm_cps[2])
	token = (SaveManager.read_world(_fm_dir.path_join("slot_0.save")).get("flags", {}) as Dictionary).get("drive_payment")
	if not (token is String):
		_row("buy_setup", "BLOCKED-no-token")
		return
	for point: String in ["2a", "2b"]:
		for fault: String in ["none", "slot_torn", "prof_torn"]:
			for entry: String in ENTRIES:
				_dir_restore(_fm_dir, _fm_cps[1 if point == "2a" else 2])
				if point == "2b":
					_file_back(_fm_dir, "profile.save", _fm_cps[1])
				_edit_file(_fm_dir.path_join("profile.save"), func(d: Dictionary) -> void: d["pending_drive"] = token)
				if fault == "slot_torn":
					_garbage(_fm_dir.path_join("slot_0.save"))
				elif fault == "prof_torn":
					_garbage(_fm_dir.path_join("profile.save"))
				var why: String = _resume(entry)
				var f: Dictionary = {}
				var verdict: String = "BLOCKED-" + why
				if why == "":
					f = _follow()
					verdict = _judge(2, f)
				_row("buy/%s/%s/%s" % [point, fault, entry], verdict, str(f))
	_quiet()


# --- driver --------------------------------------------------------------------------------------

func _run_all() -> void:
	if _want("bak_refund"):
		sc_bak_refund(false)
		sc_bak_refund(true)
	if _want("picker_stale"):
		sc_picker_stale()
	if _want("cut_arrival"):
		sc_cut_arrival()
	if _want("cloud"):
		sc_cloud("cloud_mix", 400.0, 0.0, false)
		sc_cloud("cloud_lose", 250.0, 450.0, false)
		sc_cloud("cloud_then_bak", 110.0, 0.0, true)
		sc_cloud("cloud_mix_then_bak", 400.0, 0.0, true)
	if _want("bak_then_picker"):
		sc_bak_then_picker()
	if _want("buy"):
		sc_purchase_points()
	for age: int in [0, 6, 3]:
		if _want("ver%d" % age):
			sc_versions(age)
	for age: int in [0, 6, 3]:
		if _want("fm" if age == 0 else "fm%d" % age) and (age == 0 or _only != "fm"):
			sc_fault_matrix(age)
	_quiet()


func _swap(cfg: String) -> String:
	var root: String = OS.get_environment("C256_VARIANTS")
	var errs: PackedStringArray = PackedStringArray()
	for rel: String in HOT_FILES:
		var text: String = FileAccess.get_file_as_string(root.path_join(cfg).path_join(rel))
		if text == "":
			errs.append("missing " + rel)
			continue
		var f: FileAccess = FileAccess.open("res://" + rel, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	if not errs.is_empty():
		return ", ".join(errs)
	SaveManager.finish_write()
	for rel: String in HOT_FILES:
		var s: GDScript = load("res://" + rel)
		s.source_code = FileAccess.get_file_as_string("res://" + rel)
		var err: int = s.reload(true)
		if err != OK:
			errs.append("%s reload error %d" % [rel, err])
	return ", ".join(errs)


func _has(rel: String, method: String) -> bool:
	return (load("res://" + rel) as GDScript).source_code.contains("func " + method + "(")


func _write_out() -> void:
	var out: String = OS.get_environment("C256_OUT")
	if out == "":
		return
	var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		return
	for r: Array in _rows:
		f.store_line("%s\t%s\t%s\t%s" % [r[0], r[1], r[2], r[3]])
	f.close()


func _table(cfg: String) -> Dictionary:
	var t: Dictionary = {}
	for r: Array in _rows:
		if str(r[0]) == cfg:
			t[str(r[1])] = str(r[2])
	return t


func _expected(cfg: String) -> Dictionary:
	var t: Dictionary = {}
	var path: String = "res://tools/claude2/c256/expected/%s.tsv" % cfg
	if not FileAccess.file_exists(path):
		return t
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var cols: PackedStringArray = line.split("\t")
		if cols.size() >= 2:
			t[cols[0]] = cols[1]
	return t


func test_replay_matches_the_pinned_table() -> void:
	var variants: String = OS.get_environment("C256_VARIANTS")
	var cfgs: Array = [OS.get_environment("C256_LABEL") if OS.get_environment("C256_LABEL") != "" else "base"]
	if variants != "":
		assert_true(variants.contains("/tmp/") and ProjectSettings.globalize_path("res://").contains("/tmp/"),
			"hot replacement only ever runs in a disposable copy under /tmp")
		if not (variants.contains("/tmp/") and ProjectSettings.globalize_path("res://").contains("/tmp/")):
			return
		cfgs = Array(OS.get_environment("C256_CONFIGS").split(",", false))
	for cfg: String in cfgs:
		_cfg = cfg
		if variants != "":
			var err: String = _swap(cfg)
			_row("swap", "ok" if err == "" else "BLOCKED-" + err, "has settle_paid_drive %s, set_aside_cut_landing %s" % [
				_has("systems/homeward.gd", "settle_paid_drive"), _has("systems/cradle_mode.gd", "set_aside_cut_landing")])
			if err != "":
				continue
		_run_all()
		_restore_globals()
		var want: Dictionary = _expected(cfg)
		var got: Dictionary = _table(cfg)
		if want.is_empty():
			gut.p("[c2-256] no pinned table for '%s' (%d rows printed above)" % [cfg, got.size()])
		elif _only == "":
			for name: String in want:
				assert_eq(str(got.get(name, "(missing)")), str(want[name]), "%s: %s" % [cfg, name])
			for name: String in got:
				assert_true(want.has(name) or str(got[name]).begins_with("ok"), "%s: new row %s = %s" % [cfg, name, got[name]])
	if variants != "":
		_cfg = "restore"
		var back: String = _swap("base")
		_row("swap", "ok" if back == "" else "BLOCKED-" + back)
	_write_out()
	_quiet()
	assert_gt(_rows.size(), 0, "scenarios ran")


## The acceptance check. Default: no violating row beyond the ones pinned for this label in
## tools/claude2/c256/expected/<label>.tsv (a regression guard that is green on the pinned base).
## C256_STRICT=1: no duplication, loss or softlock verdict at all; that fails on the pinned base
## by design and lists every row (docs/claude2/C256.md ranks them).
func test_acceptance_no_wallet_violation() -> void:
	var label: String = OS.get_environment("C256_LABEL") if OS.get_environment("C256_LABEL") != "" else "base"
	if OS.get_environment("C256_VARIANTS") != "":
		pending("variants mode compares tables with tools/claude2/c256/compare.py instead")
		return
	if _rows.is_empty():
		_cfg = label
		_run_all()
		_restore_globals()
	var known: Dictionary = {} if OS.get_environment("C256_STRICT") == "1" else _expected(label)
	var bad: PackedStringArray = PackedStringArray()
	var pinned: int = 0
	for r: Array in _rows:
		if str(r[0]) == label and not str(r[2]).begins_with("ok") and not str(r[1]).ends_with("_summary"):
			if str(known.get(str(r[1]), "")) == str(r[2]):
				pinned += 1
			else:
				bad.append("%s=%s" % [r[1], r[2]])
	gut.p("[c2-256] acceptance '%s': %d violating rows not pinned, %d pinned residuals" % [label, bad.size(), pinned])
	assert_eq(bad.size(), 0, "wallet violations under '%s': %s" % [label, ", ".join(bad).left(1500)])
	_quiet()

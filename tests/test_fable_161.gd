extends GutTest
## F161. Mac -> Windows -> Mac profile transfer through Steam Cloud, replayed with the real
## SteamCloud and SaveManager code on two scratch save trees and a fake cloud.
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_161.gd -gexit
## Simulated: the two computers, their clocks and Steam. Real: every byte that is written, read,
## compared, backed up and uploaded goes through steam/steam_cloud.gd and SaveManager.write_dict.

const Device := preload("res://tools/fable/f161/device.gd")
const FakeSteam := preload("res://tools/fable/f161/fake_steam.gd")
const Loss := preload("res://systems/fable/f161/loss_detector.gd")
const ROOT := "user://fable_f161"
const HOUR := 3600.0
const DAY := 86400.0
const T0 := 1796000000.0

var _base: Dictionary
var _steam: FakeSteam
var mac: Device
var win: Device
var _saved_unix: float


func before_all() -> void:
	_saved_unix = GameState.saved_unix
	_base = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.saved_unix = _saved_unix


func before_each() -> void:
	Device.wipe(ROOT)
	_steam = FakeSteam.new()


func after_all() -> void:
	Device.wipe(ROOT)


func _pair(win_clock: float) -> void:
	mac = Device.new("mac", ROOT.path_join("mac"), _steam, 0.0)
	win = Device.new("win", ROOT.path_join("win"), _steam, win_clock)


## One play session on a world slot: sets flags, raises upgrades, adds to lifetime counters.
func _play(dev: Device, slot: int, now: float, flags: Array, ups: Dictionary, minutes: float) -> Dictionary:
	var d: Dictionary = dev.read(dev.slot_path(1, slot))
	if d.is_empty():
		d = _base.duplicate(true)
	for f: String in flags:
		d["flags"][f] = true
	for u: String in ups:
		d["upgrades"][u] = maxf(float(d["upgrades"].get(u, 0)), float(ups[u]))
	d["stats"]["time_played"] = float(d["stats"].get("time_played", 0.0)) + minutes * 60.0
	assert_true(dev.write(dev.slot_path(1, slot), d, now), "%s writes slot %d" % [dev.name, slot])
	return d.duplicate(true)


func _profile(dev: Device, now: float, heirlooms: Dictionary, add_world_slot: int = -1) -> Dictionary:
	var p: Dictionary = dev.read(dev.profile_path(1))
	if p.is_empty():
		p = JSON.parse_string(JSON.stringify(CradleMode.default_profile()))
	for h: String in heirlooms:
		p["heirlooms"][h] = maxf(float(p["heirlooms"].get(h, 0)), float(heirlooms[h]))
	if add_world_slot >= 0:
		var w: Dictionary = JSON.parse_string(JSON.stringify(WorldGen.make(add_world_slot)))
		w["slot"] = add_world_slot
		p["worlds"].append(w)
	assert_true(dev.write(dev.profile_path(1), p, now), "%s writes the profile" % dev.name)
	return p.duplicate(true)


func _cloud(n: String) -> Dictionary:
	if not _steam.files.has(n):
		return {}
	var tmp: String = ROOT.path_join("probe.tmp")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(_steam.files[n])
	f.close()
	var d: Dictionary = SaveManager.read_dict(tmp)
	DirAccess.remove_absolute(tmp)
	return d


## Every readable copy of profile 1's `file` on both computers and in the cloud, by label.
func _places(file: String) -> Dictionary:
	var out: Dictionary = {}
	for dev: Device in [mac, win]:
		for ext: String in ["", ".bak", ".local_bak", ".tmp"]:
			var d: Dictionary = dev.read(dev.round_dir(1).path_join(file) + ext)
			if not d.is_empty():
				out["%s: %s%s" % [dev.name, file, ext]] = d
	var c: Dictionary = _cloud("r_p1_" + file)
	if not c.is_empty():
		out["cloud: r_p1_" + file] = c
	return out


func test_one_computer_at_a_time_online_loses_nothing() -> void:
	_pair(-3.0 * HOUR)  # even with the Windows clock three hours slow
	var inputs: Array = []
	mac.sync(T0)
	inputs.append(_play(mac, 0, T0, ["m_first_bale", "m_bot_bay"], {"scoop": 2}, 60))
	_profile(mac, T0, {"long_roots": 1})
	assert_eq(str(win.sync(T0 + DAY).get("r_p1_slot_0.save", "")), "cloud", "Windows takes the Mac's save down")
	inputs.append(_play(win, 0, T0 + DAY + 4 * HOUR, ["w_bridge", "w_scanner"], {"speed": 3}, 120))
	_profile(win, T0 + DAY + 4 * HOUR, {"deep_pockets": 2}, 1)
	_play(win, 1, T0 + DAY + 4 * HOUR, ["w2_landed"], {}, 5)
	assert_eq(str(mac.sync(T0 + 2 * DAY).get("r_p1_slot_0.save", "")), "cloud", "the Mac takes the Windows save down")
	inputs.append(_play(mac, 0, T0 + 2 * DAY, ["m_rocket"], {"lift": 1}, 30))
	win.sync(T0 + 3 * DAY)
	for dev: Device in [mac, win]:
		var live: Dictionary = dev.read(dev.slot_path(1, 0))
		assert_eq(Loss.lost(inputs, live).size(), 0, "%s: nothing any session chose is missing %s" % [dev.name, str(Loss.lost(inputs, live))])
		assert_eq(Loss.lineage_faults(dev.read(dev.profile_path(1)), [0, 1]).size(), 0, "%s: every slot is on the profile's list" % dev.name)
	assert_eq(FileAccess.get_file_as_bytes(mac.slot_path(1, 0)), FileAccess.get_file_as_bytes(win.slot_path(1, 0)), "both computers hold the same bytes")
	assert_eq(FileAccess.get_file_as_bytes(mac.profile_path(1)), FileAccess.get_file_as_bytes(win.profile_path(1)), "and the same profile")


## The Mac plays offline; Windows plays later in real time but its clock is three hours slow.
func _fork(win_clock: float) -> Dictionary:
	_pair(win_clock)
	var o: Dictionary = {}
	mac.sync(T0)
	o["v1"] = _play(mac, 0, T0, ["m_first_bale", "m_bot_bay"], {"scoop": 2}, 60)
	_profile(mac, T0, {"long_roots": 1})
	win.sync(T0 + DAY)
	mac.online = false
	o["M"] = _play(mac, 0, T0 + DAY + 1 * HOUR, ["m_rocket", "m_garden"], {"lift": 1}, 30)
	o["Mp"] = _profile(mac, T0 + DAY + 1 * HOUR, {"long_roots": 2})
	o["W"] = _play(win, 0, T0 + DAY + 2 * HOUR, ["w_bridge", "w_scanner"], {"speed": 3}, 120)
	o["Wp"] = _profile(win, T0 + DAY + 2 * HOUR, {"deep_pockets": 2}, 1)
	o["W1"] = _play(win, 1, T0 + DAY + 2 * HOUR, ["w2_landed"], {}, 5)
	return o


func test_fork_with_a_slow_windows_clock_the_older_mac_play_overwrites_the_cloud() -> void:
	var o: Dictionary = _fork(-3.0 * HOUR)
	assert_true(Loss.is_fork(o["M"], o["W"]), "the detector sees two branches: each has what the other lacks")
	assert_lt(float(o["W"]["saved_unix"]), float(o["M"]["saved_unix"]), "the later play carries the older stamp")
	assert_eq(_cloud("r_p1_slot_0.save")["flags"].get("w_bridge"), true, "before the Mac returns the cloud holds the Windows play")
	# The Mac comes back online.
	mac.online = true
	var res: Dictionary = mac.sync(T0 + DAY + 3 * HOUR)
	assert_eq(str(res.get("r_p1_slot_0.save")), "local", "the Mac's stamp is newer, so the Mac uploads")
	var gone: Dictionary = Loss.lost([o["M"], o["W"]], _cloud("r_p1_slot_0.save"))
	assert_true(gone.has("flag:w_bridge") and gone.has("flag:w_scanner") and gone.has("upgrade:speed"), "the cloud lost the Windows choices %s" % str(gone.keys()))
	assert_eq(Loss.find("flag:w_bridge", 1.0, _places("slot_0.save")), ["win: slot_0.save"] as Array[String], "they now exist on the Windows disk only; Steam kept no copy")
	# The profile and the second world come from different computers.
	assert_eq(str(res.get("r_p1_profile.save")), "local", "the Mac's profile wins too")
	assert_eq(str(res.get("r_p1_slot_1.save")), "cloud", "but the Windows world file comes down")
	assert_eq(Loss.lineage_faults(mac.read(mac.profile_path(1)), [0, 1]), ["slot_1.save has no world on the profile's list"] as Array[String], "a world file with no world: mixed lineage")
	assert_true(Loss.lost([o["Mp"], o["Wp"]], _cloud("r_p1_profile.save")).has("heirloom:deep_pockets"), "and the heirloom bought on Windows is gone from the cloud")
	# Windows starts again.
	var res2: Dictionary = win.sync(T0 + DAY + 4 * HOUR)
	assert_eq(str(res2.get("r_p1_slot_0.save")), "cloud", "Windows takes the Mac's save")
	assert_eq(Loss.find("flag:w_bridge", 1.0, _places("slot_0.save")), ["win: slot_0.save.local_bak"] as Array[String], "two hours of play now live in one .local_bak file")
	print("[f161] slow Windows clock: lost from every live copy: %s; last copy: %s" % [str(Loss.lost([o["M"], o["W"]], win.read(win.slot_path(1, 0))).keys()), str(Loss.find("flag:w_bridge", 1.0, _places("slot_0.save")))])
	# One more round trip and that backup is overwritten.
	_play(win, 0, T0 + DAY + 5 * HOUR, [], {}, 10)
	win.online = false
	_play(win, 0, T0 + DAY + 5.5 * HOUR, ["w_late"], {}, 10)  # an unsynced local save
	_play(mac, 0, T0 + 2 * DAY, ["m_more"], {}, 10)
	win.online = true
	assert_eq(str(win.sync(T0 + 2 * DAY + HOUR).get("r_p1_slot_0.save")), "cloud")
	assert_eq(Loss.find("flag:w_bridge", 1.0, _places("slot_0.save")).size(), 0, "after the next download the Windows branch is in no file anywhere")


func test_fork_with_a_fast_windows_clock_the_newest_mac_play_goes_to_the_backup() -> void:
	# Same replay, but Windows played FIRST in real time and its clock is three hours fast.
	_pair(3.0 * HOUR)
	mac.sync(T0)
	_play(mac, 0, T0, ["m_first_bale"], {"scoop": 2}, 60)
	win.sync(T0 + DAY)
	mac.online = false
	var w: Dictionary = _play(win, 0, T0 + DAY + 1 * HOUR, ["w_bridge"], {"speed": 3}, 120)
	var m: Dictionary = _play(mac, 0, T0 + DAY + 2 * HOUR, ["m_rocket"], {"lift": 1}, 30)  # the newest play
	mac.online = true
	assert_eq(str(mac.sync(T0 + DAY + 3 * HOUR).get("r_p1_slot_0.save")), "cloud", "the older Windows play wins on its fast stamp")
	var gone: Dictionary = Loss.lost([m, w], mac.read(mac.slot_path(1, 0)))
	assert_true(gone.has("flag:m_rocket") and gone.has("upgrade:lift"), "the Mac's newest choices left the live save %s" % str(gone.keys()))
	assert_eq(Loss.find("flag:m_rocket", 1.0, _places("slot_0.save")), ["mac: slot_0.save.local_bak"] as Array[String])
	print("[f161] fast Windows clock: lost from the live save: %s; last copy: mac slot_0.save.local_bak" % str(gone.keys()))


func test_with_honest_clocks_a_fork_still_loses_one_branch() -> void:
	var o: Dictionary = _fork(0.0)
	mac.online = true
	assert_eq(str(mac.sync(T0 + DAY + 3 * HOUR).get("r_p1_slot_0.save")), "cloud", "the later Windows play wins")
	var gone: Dictionary = Loss.lost([o["M"], o["W"]], mac.read(mac.slot_path(1, 0)))
	assert_true(gone.has("flag:m_rocket") and gone.has("flag:m_garden") and gone.has("upgrade:lift"), "the Mac's offline choices are not in the result %s" % str(gone.keys()))
	assert_false(gone.has("flag:w_bridge"))


func test_the_detector_raises_no_alarm_for_plain_progress_or_spending() -> void:
	var a: Dictionary = _base.duplicate(true)
	a["flags"]["x"] = true
	a["upgrades"]["scoop"] = 2
	a["stats"]["time_played"] = 100.0
	a["currencies"]["cubes"] = BigNum.from_float(500.0).serialize()
	assert_false(Loss.is_fork(a, a.duplicate(true)), "the same save twice")
	var b: Dictionary = a.duplicate(true)
	b["flags"]["y"] = true
	b["upgrades"]["scoop"] = 3
	b["stats"]["time_played"] = 400.0
	b["currencies"]["cubes"] = BigNum.from_float(20.0).serialize()  # spent
	b["saved_unix"] = 5.0  # an older stamp on the later save
	assert_false(Loss.is_fork(a, b), "a later save of the same game, with less money and an older stamp")
	assert_eq(Loss.lost([a, b], b).size(), 0, "keeping the later one loses nothing")
	assert_eq(Loss.lost([a, b], a).keys().size(), 3, "keeping the earlier one loses exactly the flag, the level and the play time")
	var c: Dictionary = a.duplicate(true)
	c["flags"]["z"] = true
	assert_true(Loss.is_fork(b, c), "two saves that each add a flag are a fork")

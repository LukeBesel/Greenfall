extends GutTest
## F162. Faults in Steam Remote Storage during start-up sync: timed-out reads, partial reads,
## stale size reports, short listings. Which write destroys a newer save this computer never saw?
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_162.gd -gexit
## Simulated: Steam (tools/fable/f161/fake_steam.gd) and the two computers. Real: SteamCloud.

const Device := preload("res://tools/fable/f161/device.gd")
const FakeSteam := preload("res://tools/fable/f161/fake_steam.gd")
const SafeCloud := preload("res://systems/fable/f162/safe_cloud.gd")
const ROOT := "user://fable_f162"
const T0 := 1796000000.0
const HOUR := 3600.0
const FAULTS: Array[String] = ["none", "timeout", "partial", "size_half", "size_zero", "size_big", "count_short", "name_timeout"]
const STATES: Array[String] = ["local_older", "local_missing", "local_newer"]

var _base: Dictionary
var _saved_unix: float


func before_all() -> void:
	_saved_unix = GameState.saved_unix
	_base = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.saved_unix = _saved_unix


func before_each() -> void:
	Device.wipe(ROOT)


func after_all() -> void:
	Device.wipe(ROOT)


## A save big enough to span several compressed blocks, like a real one.
func _save(tag: String) -> Dictionary:
	var d: Dictionary = _base.duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tag)
	for i: int in 300:
		d["flags"]["pad_%d" % i] = "%x%x%x" % [rng.randi(), rng.randi(), rng.randi()]
	d["flags"]["made_on"] = tag
	return d


## What a file is, by its bytes (never by parsing: a cut compressed file does not parse reliably).
func _kind(bytes: PackedByteArray, mine: PackedByteArray, theirs: PackedByteArray) -> String:
	if bytes.is_empty():
		return "none"
	if bytes == theirs:
		return "other"
	if not mine.is_empty() and bytes == mine:
		return "me"
	if bytes.size() < theirs.size() and bytes == theirs.slice(0, bytes.size()):
		return "cut"
	return "?"


func _ack() -> void:
	# The real reader logs "Parse JSON failed" for cut files; that is the fault under test.
	for e: Variant in get_errors():
		e.handled = true


func _stamp(bytes: PackedByteArray) -> float:
	return SteamCloud.saved_unix_of_bytes(bytes)


func _set_fault(steam: FakeSteam, fault: String, name: String) -> void:
	steam.clear_faults()
	var size: int = (steam.files.get(name, PackedByteArray()) as PackedByteArray).size()
	match fault:
		"timeout": steam.read_fault[name] = "timeout"
		"partial": steam.read_fault[name] = "partial"
		"size_half": steam.size_fault[name] = size / 2
		"size_zero": steam.size_fault[name] = 0
		"size_big": steam.size_fault[name] = size * 2
		"count_short": steam.count_fault = 0
		"name_timeout":
			for i: int in steam.files.size():
				steam.name_fault[i] = true


## One cell: the other computer's save is in the cloud at T0 + 2 h; this computer has an older
## copy, none, or a newer one; it starts up with `fault` on that file. Returns what happened.
func _cell(state: String, fault: String, safe: bool, starts: int = 1) -> Dictionary:
	Device.wipe(ROOT)
	var steam := FakeSteam.new()
	var other := Device.new("other", ROOT.path_join("other"), steam)
	var me := Device.new("me", ROOT.path_join("me"), steam)
	if safe:
		me.cloud = SafeCloud.new(steam)
	me.online = false
	match state:
		"local_older": me.write(me.slot_path(1, 0), _save("me"), T0 + HOUR)
		"local_newer": me.write(me.slot_path(1, 0), _save("me"), T0 + 3 * HOUR)
	other.write(other.slot_path(1, 0), _save("other"), T0 + 2 * HOUR)
	var name: String = "r_p1_slot_0.save"
	var cloud_before: PackedByteArray = steam.files[name]
	var mine: PackedByteArray = FileAccess.get_file_as_bytes(me.slot_path(1, 0)) if FileAccess.file_exists(me.slot_path(1, 0)) else PackedByteArray()
	steam.writes.clear()
	me.online = true
	var res: Dictionary = {}
	for i: int in starts:
		_set_fault(steam, fault if i == 0 else "none", name)
		res = me.sync(T0 + 4 * HOUR + i * HOUR)
	steam.clear_faults()
	# A write destroys a newer unseen save when the cloud held the other computer's newer bytes
	# and no longer does.
	var destroyed: int = 0
	if state != "local_newer":
		for w: Dictionary in steam.writes:
			if w["old_bytes"] == cloud_before and steam.files.get(w["name"], PackedByteArray()) != cloud_before:
				destroyed += 1
	var local_bytes: PackedByteArray = FileAccess.get_file_as_bytes(me.slot_path(1, 0)) if FileAccess.file_exists(me.slot_path(1, 0)) else PackedByteArray()
	return {"result": str(res.get("r_p1_slot_0.save", "-")), "destroyed": destroyed, "cloud_intact": steam.files[name] == cloud_before,
		"cloud_made_on": _kind(steam.files[name], mine, cloud_before), "local_made_on": _kind(local_bytes, mine, cloud_before),
		"local_bytes": local_bytes, "cloud_bytes": steam.files[name]}


func _dump(bytes: PackedByteArray) -> String:
	var tmp: String = ROOT.path_join("probe.tmp")
	DirAccess.make_dir_recursive_absolute(ROOT)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return tmp


func test_which_faults_make_todays_sync_destroy_a_newer_unseen_save() -> void:
	var destroying: Array[String] = []
	var corrupting: Array[String] = []
	for state: String in STATES:
		for fault: String in FAULTS:
			var c: Dictionary = _cell(state, fault, false)
			print("[f162] today  %-13s %-12s -> %-5s cloud now %-6s local now %-6s%s" % [state, fault, c.result, c.cloud_made_on, c.local_made_on, "  DESTROYED the newer cloud save" if c.destroyed > 0 else ""])
			if c.destroyed > 0:
				destroying.append("%s/%s" % [state, fault])
			if c.local_made_on == "cut":
				corrupting.append("%s/%s" % [state, fault])
			if fault == "none" or fault == "size_big":
				assert_eq(int(c.destroyed), 0, "%s %s: no loss without a real fault" % [state, fault])
	# An older local copy plus any failed read of the newer cloud copy: the older one is uploaded.
	assert_eq(destroying, ["local_older/timeout", "local_older/partial", "local_older/size_half", "local_older/size_zero"] as Array[String], "the destroying cells")
	# No local copy plus a short read: the truncated bytes become the local save.
	assert_eq(corrupting, ["local_missing/partial", "local_missing/size_half"] as Array[String], "the cells that write an unreadable local save")
	_ack()


func test_a_truncated_download_destroys_the_cloud_copy_on_the_next_start() -> void:
	# Start 1 downloads half a file as slot_0.save. Start 2, with Steam healthy again, sees an
	# unreadable local file, falls back to its file time (now), and uploads it over the good copy.
	for fault: String in ["partial", "size_half"]:
		var c: Dictionary = _cell("local_missing", fault, false, 2)
		assert_eq(str(c.result), "local", "%s: on the second start the broken local file wins on its file time" % fault)
		assert_eq(str(c.cloud_made_on), "cut", "%s: the cloud copy is now the truncated file" % fault)
		assert_false(bool(c.cloud_intact))
		print("[f162] today  local_missing %s, two starts: the cloud save is replaced by the first %d of its %d bytes" % [fault, (c.cloud_bytes as PackedByteArray).size(), (c.cloud_bytes as PackedByteArray).size() * 2])
	_ack()


func test_a_short_listing_lets_legacy_adoption_overwrite_profile_one() -> void:
	# The cloud holds a pre-profile flat save (slot_0.save) and profile 1's newer copy
	# (p1_slot_0.save). adopt_legacy lists the cloud once; if the listing misses the p1 copy it
	# writes the old bytes over it.
	for safe: bool in [false, true]:
		Device.wipe(ROOT)
		var steam := FakeSteam.new()
		var me := Device.new("me", ROOT.path_join("me"), steam)
		if safe:
			me.cloud = SafeCloud.new(steam)
		var old_path: String = ROOT.path_join("old/slot_0.save")
		var new_path: String = ROOT.path_join("new/slot_0.save")
		for p: Array in [[old_path, "legacy", T0], [new_path, "profile one", T0 + 50 * HOUR]]:
			DirAccess.make_dir_recursive_absolute(str(p[0]).get_base_dir())
			var d: Dictionary = _save(p[1])
			d["saved_unix"] = p[2]
			SaveManager.write_dict(p[0], d)
		steam.files["slot_0.save"] = FileAccess.get_file_as_bytes(old_path)
		steam.files["p1_slot_0.save"] = FileAccess.get_file_as_bytes(new_path)
		steam.count_fault = 1  # the listing stops after the first file
		var adopted: int = me.cloud.adopt_legacy("p1_")
		steam.clear_faults()
		var now: String = str(SaveManager.read_dict(_dump(steam.files["p1_slot_0.save"]))["flags"]["made_on"])
		if safe:
			assert_eq(adopted, 0, "checked: nothing adopted")
			assert_eq(now, "profile one", "checked: profile 1's save is untouched")
		else:
			assert_eq(adopted, 1, "today: the legacy file is 'adopted'")
			assert_eq(now, "legacy", "today: profile 1's newer cloud save is replaced by the 50 hour older one")
		print("[f162] %s short listing during legacy adoption: p1_slot_0.save is now the '%s' save" % ["checked" if safe else "today ", now])
	_ack()


func test_checked_reads_destroy_nothing_and_change_nothing_when_steam_is_healthy() -> void:
	for state: String in STATES:
		for fault: String in FAULTS:
			for starts: int in [1, 2]:
				var c: Dictionary = _cell(state, fault, true, starts)
				assert_eq(int(c.destroyed), 0, "checked %s %s x%d: no newer save destroyed" % [state, fault, starts])
				assert_ne(str(c.local_made_on), "cut", "checked %s %s x%d: no cut local save" % [state, fault, starts])
				assert_ne(str(c.cloud_made_on), "cut", "checked %s %s x%d: the cloud copy stays whole" % [state, fault, starts])
				if starts == 1 and fault in ["timeout", "partial", "size_half", "size_zero"]:
					assert_eq(str(c.result), "unread", "checked %s %s: the file is left alone this start" % [state, fault])
					assert_true(bool(c.cloud_intact), "and the cloud bytes are untouched")
				if starts == 2 or fault in ["none"]:
					# With Steam healthy (again) the outcome is exactly today's outcome without faults.
					var plain: Dictionary = _cell(state, "none", false, 1)
					assert_eq(str(c.cloud_made_on), str(plain.cloud_made_on), "checked %s %s x%d: same winner in the cloud as today's healthy sync" % [state, fault, starts])
					assert_eq(str(c.local_made_on), str(plain.local_made_on), "and on disk")
				if fault == "none":
					var plain2: Dictionary = _cell(state, "none", false, starts)
					assert_eq(c.local_bytes, plain2.local_bytes, "checked %s healthy: byte-identical local save" % state)
					assert_eq(c.cloud_bytes, plain2.cloud_bytes, "and cloud save")
	_ack()


func test_a_save_during_play_does_not_replace_an_unread_cloud_copy() -> void:
	Device.wipe(ROOT)
	var steam := FakeSteam.new()
	var other := Device.new("other", ROOT.path_join("other"), steam)
	var me := Device.new("me", ROOT.path_join("me"), steam)
	var safe: SafeCloud = SafeCloud.new(steam)
	me.cloud = safe
	me.online = false
	me.write(me.slot_path(1, 0), _save("me"), T0 + HOUR)
	other.write(other.slot_path(1, 0), _save("other"), T0 + 2 * HOUR)
	me.online = true
	steam.read_fault["r_p1_slot_0.save"] = "timeout"
	var res: Dictionary = me.sync(T0 + 3 * HOUR)
	var held: Dictionary = {}
	for k: String in res:
		if str(res[k]) == "unread":
			held[k] = true
	assert_true(held.has("r_p1_slot_0.save"))
	var before: PackedByteArray = steam.files["r_p1_slot_0.save"]
	# Today: the next autosave uploads (SteamService.on_saved -> push) and the unseen save is gone.
	assert_false(safe.push_unless_held(me.slot_path(1, 0), held), "the held file is not uploaded")
	assert_eq(steam.files["r_p1_slot_0.save"], before, "the other computer's save is still in the cloud")
	assert_true(SteamCloud.new(steam).push(me.slot_path(1, 0)), "today's push uploads without looking")
	assert_ne(steam.files["r_p1_slot_0.save"], before, "and replaces it")
	_ack()


func test_whole_catches_every_cut_of_a_real_save_and_passes_the_real_file() -> void:
	var path: String = ROOT.path_join("w/slot_0.save")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	assert_true(SaveManager.write_dict(path, _save("whole")))
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	assert_true(SafeCloud.whole(bytes), "the file SaveManager wrote is whole (%d bytes)" % bytes.size())
	var missed: int = 0
	for cut: int in bytes.size():
		missed += 1 if SafeCloud.whole(bytes.slice(0, cut)) else 0
	assert_eq(missed, 0, "every one of the %d shorter prefixes is caught" % bytes.size())
	var longer: PackedByteArray = bytes.duplicate()
	longer.append_array(PackedByteArray([0, 0, 0, 0]))
	assert_false(SafeCloud.whole(longer), "and a file with bytes added")
	_ack()

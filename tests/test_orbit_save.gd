extends GutTest
## [orbB] The globe's save (core/save_orbit.gd): schema upgrades, sites, positions as direction + height.


func test_schema1_upgrades_to_current() -> void:
	var od: Dictionary = {"schema": 1, "seed": 4471, "cells_n": 163842, "lumi": {"at": [0.0, 1.0, 0.0, 0.5]}}
	OrbitSave.migrate(od)
	assert_eq(int(od["schema"]), OrbitSave.SCHEMA)
	assert_eq(str(od["planet_id"]), "verdance", "B1 saves were Verdance")
	assert_eq(int(od["freq"]), 128)
	assert_true(od.has("hubs"))
	assert_eq((od["lumi"] as Dictionary)["at"], [0.0, 1.0, 0.0, 0.5], "positions untouched")


func test_empty_stays_empty() -> void:
	assert_true(OrbitSave.migrate({}).is_empty(), "no globe save: nothing to upgrade")


func test_sites_round_trip() -> void:
	var sites: Array[Dictionary] = [{"cell": 99758, "index": 0, "dir": Vector3.UP}, {"cell": 143620, "index": 1}]
	var od: Dictionary = {"sites": OrbitSave.sites_to_array(sites)}
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(od))  # as it comes back from disk
	assert_eq(OrbitSave.site_cells(parsed), PackedInt32Array([99758, 143620]))
	assert_eq(OrbitSave.hub_level({"hubs": {"1": {"level": 3}}}, 1), 3)
	assert_eq(OrbitSave.hub_level({}, 0), 1, "a hub without state starts at level 1")


func test_updated_base64_matches_direct_encoding_across_blocks_and_padding() -> void:
	var encoder := OrbitSave.PackedField.new()
	var width := OrbitSave.PackedField.BYTES
	var data := PackedByteArray()
	assert_eq(encoder.encode(data), "")
	for size: int in [1, 2, width, 7 * width, 7 * width + 1, 7 * width + 2, width + 2]:
		data.resize(size)
		data.fill(19)
		assert_true(encoder.encode(data) == Marshalls.raw_to_base64(data), "resize to %d bytes" % size)
		for at: int in [0, width - 1, width, 4 * width + 1, size - 1]:
			if at < 0 or at >= size:
				continue
			data[at] ^= 127
			var expected := Marshalls.raw_to_base64(data)
			assert_true(encoder.encode(data) == expected, "change at byte %d of %d" % [at, size])
			assert_true(encoder.encode(data) == expected, "unchanged bytes")
		data.fill(83)
		assert_true(encoder.encode(data) == Marshalls.raw_to_base64(data), "all blocks changed")
	data.clear()
	assert_eq(encoder.encode(data), "")


func test_slots_remain_independent_during_crew_work_and_reload() -> void:
	var planet := PlanetData.new(4471, 5)
	planet.generate()
	var cells := SphereCells.from_planet(planet)
	var first := {"planet": planet.to_dict(), "cells": cells.to_dict()}
	var stem := "user://orbit_%s_%s_slot_" % [OS.get_process_id(), Time.get_ticks_usec()]
	var written := [false]
	var task := WorkerThreadPool.add_task(func() -> void:
		written[0] = SaveManager.write_dict(stem + "0.save", first))
	# Direct writes to the survey and changes to the playable cells happen
	# while the first slot is writing. Include both ends of the same map.
	for i: int in [0, 3072, 9600, cells.n - 1]:
		planet.junk[i] = 0.25
		planet.state[i] = PlanetData.State.CLEAN
		cells.set_junk(i, 0.75)
		cells.set_state(i, PlanetData.State.GROWING)
		cells.set_level(i, 4)
		cells.set_flag(i, SphereCells.F_HUB)
	var second := {"planet": planet.to_dict(), "cells": cells.to_dict()}
	WorkerThreadPool.wait_for_task_completion(task)
	assert_true(written[0])
	assert_true(SaveManager.write_dict(stem + "1.save", second))
	assert_true(second.planet.junk == Marshalls.raw_to_base64(planet.junk.to_byte_array()))
	assert_true(second.planet.state == Marshalls.raw_to_base64(planet.state))
	assert_true(second.cells.junk == Marshalls.raw_to_base64(cells.junk.to_byte_array()))
	for key: String in ["state", "level", "flags"]:
		assert_true(second.cells[key] == Marshalls.raw_to_base64(cells.get(key)), key)
	for slot: int in [0, 1, 0]:
		var expected := first if slot == 0 else second
		var saved := SaveManager.read_dict(stem + str(slot) + ".save")
		assert_true(saved == JSON.parse_string(JSON.stringify(expected)), "slot %d saved its own snapshot" % slot)
		assert_true(planet.apply_dict(saved.get("planet", {})))
		assert_true(cells.apply_dict(saved.get("cells", {})))
		assert_true(planet.to_dict() == expected.planet)
		assert_true(cells.to_dict() == expected.cells)
	for slot: int in [0, 1]:
		DirAccess.remove_absolute(stem + str(slot) + ".save")

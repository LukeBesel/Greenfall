extends GutTest
## [O207] Peak transient allocations of a save. The write (SaveManager.write_dict) turned the whole
## save into one JSON String (4 bytes a character in Godot) before UTF-8: on Anvil 11.4 M
## characters, the largest single allocation of an autosave (tools/opus/o207: +83 MB peak on the
## worker thread). The diff in docs/opus/O207.md builds the same bytes one value at a time.
## These tests hold on 6762a034 (the reference is JSON.stringify itself) and with the diff
## (SaveManager.json_bytes must give byte-identical output).

func _sample_save() -> Dictionary:
	var cells := PackedByteArray()
	cells.resize(200000)
	for i: int in cells.size():
		cells[i] = (i * 7919) % 251
	return {"version": 7, "saved_unix": 1797743366.56291, "created_unix": 1.5,
		"currencies": {"cubes": {"m": 1.25, "e": 3}, "glass": {"m": 0.0, "e": 0}},
		"flags": {"zeta": true, "alpha": [1, 2.5, "three", null], "Beta": {"x": -0.000001, "é": "ü\n\"q\" \\ tab\t"}},
		"stats": {}, "world": {}, "districts": {}, "parts": [], "upgrades": {"b": 2, "a": 1},
		"orbit": {"schema": 1, "planet_id": "anvil", "cells": {"junk": Marshalls.raw_to_base64(cells), "state": "AAAA"},
			"planet": {"seed": 4471, "data": Marshalls.raw_to_base64(cells.slice(0, 50000))},
			"robots": {"v": 1, "robots": [{"name": "A", "hub": 500, "dir": [0, 1, 0]}]}, "empty": {}, "list": []},
		"10": "numeric-looking key", "_": "underscore"}


func test_reference_parses_back() -> void:
	var d := _sample_save()
	var back: Variant = JSON.parse_string(JSON.stringify(d))
	assert_true(back is Dictionary and (back as Dictionary).has("orbit"), "the reference text is a save")


func test_piecewise_bytes_equal_stringify() -> void:
	if not SaveManager.has_method("json_bytes"):
		pending("O207: SaveManager.json_bytes is the proposed diff (not on 6762a034)")
		return
	var d := _sample_save()
	var ref := JSON.stringify(d).to_utf8_buffer()
	var got: PackedByteArray = SaveManager.json_bytes(d)
	assert_eq(got.size(), ref.size(), "same length")
	assert_true(got == ref, "byte-identical to JSON.stringify(d).to_utf8_buffer()")
	if got != ref:
		for i: int in mini(got.size(), ref.size()):
			if got[i] != ref[i]:
				gut.p("first difference at byte %d: reference ...%s... output ...%s..." % [i, ref.slice(maxi(0, i - 40), i + 40).get_string_from_utf8(), got.slice(maxi(0, i - 40), i + 40).get_string_from_utf8()])
				break
	for depth: int in [0, 1, 3, 5]:
		assert_true(SaveManager.json_bytes(d, depth) == ref, "identical at depth %d (%d bytes)" % [depth, ref.size()])


func test_piecewise_bytes_with_non_string_keys() -> void:
	if not SaveManager.has_method("json_bytes"):
		pending("O207: SaveManager.json_bytes is the proposed diff (not on 6762a034)")
		return
	# Integer and Vector-free keys at the top two levels (JSON.stringify writes them as strings).
	var d := {"a": {3: 1, 10: [1, 2], "x": "é"}, 7: {"k": 1.5}, "u": "ü \"q\""}
	var ref := JSON.stringify(d).to_utf8_buffer()
	assert_true(SaveManager.json_bytes(d) == ref, "identical with int keys: %s" % ref.get_string_from_utf8())
	assert_false(JSON.parse_string(SaveManager.json_bytes(d).get_string_from_utf8()) == null, "parses back")


func test_piecewise_bytes_equal_on_the_live_state() -> void:
	if not SaveManager.has_method("json_bytes"):
		pending("O207: SaveManager.json_bytes is the proposed diff (not on 6762a034)")
		return
	var d := GameState.to_dict()
	assert_true(SaveManager.json_bytes(d) == JSON.stringify(d).to_utf8_buffer(), "the current GameState serialises identically")

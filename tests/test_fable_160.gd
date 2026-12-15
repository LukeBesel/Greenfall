extends GutTest
## [F160] The combined Verdance economy replay (tools/fable/f160/combined.py, built on
## tools/verdance_pace.py). Runs it on 24 seeds and checks the findings of docs/fable/F160.md.

func _run(args: Array) -> Array:
	var out: Array = []
	var full: Array = [ProjectSettings.globalize_path("res://tools/fable/f160/combined.py")]
	full.append_array(args)
	var code := OS.execute("python3", full, out, true)
	return [code, "\n".join(out)]


func test_the_findings_hold_on_24_seeds() -> void:
	var got := _run(["--seeds", "24", "--check"])
	assert_eq(got[0], 0, str(got[1]).right(600))
	assert_string_contains(str(got[1]), "Player: direct")
	assert_false("CHECK FAILED" in str(got[1]))


func test_the_numbers_behind_the_report() -> void:
	var got := _run(["--seeds", "24", "--json"])
	assert_eq(got[0], 0)
	var data: Dictionary = JSON.parse_string(str(got[1]))
	var direct: Dictionary = data.players.direct
	assert_almost_eq(float(direct["no drops: none"].median), 219.3, 0.2, "the pace model's own direct route, unchanged")
	assert_between(float(direct["all four"].median), 218.0, 228.0, "direct with all four delays")
	assert_eq(float(direct["all four"].inside), 1.0, "every seed inside 3.5 to 5 hours")
	assert_between(float(direct._removed.build.median), 2.5, 8.0, "manual build waits cost minutes, not tens of minutes")
	assert_almost_eq(float(direct._removed.local.median), 0.0, 0.5, "the hauler is not the limit before the gate")
	assert_gt(float(direct["all four"].cash_wait), 3.0 * float(direct["all four"].parts_wait), "cubes, not Parts, are waited for")
	assert_lt(float(data.players.focused["all four"].p90), 210.0, "a focused player is through before 3.5 hours")
	assert_between(float(data.players.exploring["all four"].median), 240.0, 265.0)
	assert_gt(float(data.players.exploring["no drops: scarce"].median), 300.0, "without part drops and with low salvage: past 5 hours")
	for player: String in data.players:
		assert_eq(int(data.players[player]["all four"].stalled), 0, "%s: no stalled run" % player)

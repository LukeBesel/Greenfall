extends GutTest
## [x025] Tidewell's and Rime's first two hubs build the landmark their data names
## (data/planets.json hubs[].landmark.kind), and say so through landmark_info() as HubPurpose and
## planet_smoke read it. Fails on base 6762a034 (no prefab site has landmark_info); passes with the
## X025 diff (docs/opus/X025.md).

var root: Node3D


func before_each() -> void:
	root = Node3D.new()
	add_child_autofree(root)


func _site(planet: String, hub_i: int) -> Node3D:
	var hub: Dictionary = HubPlan.entry(planet, hub_i)
	var sid: String = str(hub.get("prefab", ""))
	var opts: Dictionary = {"hub": hub, "hub_index": hub_i, "seed": 1234}
	if planet == "tidewell":
		return TideSite.place(sid, root, 0, 0.0, opts)
	return RimeHubSite.place(sid, root, 0, 0.0, opts)


func _check(planet: String, hub_i: int) -> void:
	var want: String = HubPlan.landmark_kind(planet, hub_i)
	var s: Node3D = _site(planet, hub_i)
	assert_true(s.has_method("landmark_info"), "%s hub %d: the site answers landmark_info" % [planet, hub_i])
	if not s.has_method("landmark_info"):
		return
	var li: Dictionary = s.call("landmark_info")
	assert_eq(str(li.get("kind", "")), want, "%s hub %d: the data's landmark" % [planet, hub_i])
	assert_true(li.get("pos") is Vector3 and li.get("top") is Vector3, "%s hub %d: console and top" % [planet, hub_i])
	if li.get("pos") is Vector3 and li.get("top") is Vector3:
		assert_gt((li["top"] as Vector3).y, (li["pos"] as Vector3).y + 5.0, "the top stands above the console")
		var d: float = Vector2((li["pos"] as Vector3).x, (li["pos"] as Vector3).z).length()
		assert_lt(d, float(s.get("radius")), "%s hub %d: the console is inside the site (%.0f m)" % [planet, hub_i, d])
	# Its foot is kept off the junk (the site's _decks) and it has colliders.
	var lm: Node = null
	for c: Node in s.get_children():
		if c is HubLandmarkNode:
			lm = c
	assert_not_null(lm, "the kit model is in the site")
	if lm:
		var foot: Vector3 = (lm as Node3D).position
		var kept: bool = false
		for dk: Vector3 in s.get("_decks"):
			if Vector2(dk.x - foot.x, dk.y - foot.z).length() < 0.01 and dk.z >= HubLandmarks.foot(want, planet) - 0.01:
				kept = true
		assert_true(kept, "%s hub %d: its foot is on the junk keep-off list" % [planet, hub_i])
	# Its look follows the stage.
	s.call("set_state", 1, 0.5)
	if lm:
		assert_eq((lm as HubLandmarkNode).state, HubLandmarks.state_for_level(2), "woken look at stage 1")


func test_tidewell_start_and_first_hub() -> void:
	_check("tidewell", 0)
	_check("tidewell", 1)


func test_rime_start_and_first_hub() -> void:
	_check("rime", 0)
	_check("rime", 1)


func test_kind_for_ignores_non_kit_kinds() -> void:
	assert_eq(PrefabLandmark.kind_for({"landmark": {"name": "Ore Silo"}}), "", "Ochre names no kind")
	assert_eq(PrefabLandmark.kind_for({"landmark": {"kind": "nope"}}), "", "unknown kind")
	assert_eq(PrefabLandmark.kind_for({"landmark": {"kind": "lighthouse"}}), "lighthouse")


## Clearance: the models' solids against the sites' other colliders (tools/opus/x025/overlap_probe.gd).
func test_clearance() -> void:
	var lines: PackedStringArray = load("res://tools/opus/x025/overlap_probe.gd").run(root)
	for l: String in lines:
		print(l)
		assert_true(l.contains("overlaps 0 "), l)
	assert_eq(lines.size(), 7)

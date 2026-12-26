extends GutTest
## Everything the Codex, the collection and the Museum list can be found (data only: tools/find_proof.gd
## picks each find up on the globe).

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


## The landmark models that can stand on some planet.
func _landmarks_laid() -> Array[String]:
	var out: Array[String] = []
	for pid: String in PLANETS:
		PlanetLook.register_junk(pid)
		# As the globe does (orbit_planet.gd): by the biome's name. Ochre's loose junk comes from another set.
		for d: Dictionary in Economy.landmarks_for(str(PlanetLook.junk(pid).get("biome", ""))):
			out.append(str(d["id"]))
	return out


func test_every_landmark_of_the_codex_stands_somewhere() -> void:
	var laid: Array[String] = _landmarks_laid()
	var kinds: Array[String] = []
	for e: Dictionary in Codex.entries():
		if str(e["cat"]) != "landmarks":
			continue
		kinds.append(str(e["id"]))
		assert_true(str(e["id"]) in laid, "%s stands on a planet" % e["id"])
		assert_true(AssetLib.has_model(str(e["id"])), "%s has a model" % e["id"])
		assert_true(str(e["desc"]) != "" and str(e["hint"]) != "Not found yet.", "%s has its text" % e["id"])
	assert_eq(int((Achievements.def("landmarks_all")["cond"] as Dictionary)["target"]), kinds.size(), "\"every kind of landmark\" is every kind")
	for bs: Array in [Economy.landmarks, Economy.landmarks_for("dust_dunes")]:
		var share: float = 0.0
		for d: Dictionary in bs:
			share += float(d["count"]) / SphereField.FLAT_DISTRICT_HEXES
		assert_lt(share, 1.0, "the last landmark of the list still gets rolled")


func test_every_shown_entry_has_a_way_to_unlock() -> void:
	var docs: Dictionary = Homeward.cfg().get("docs", {})
	var code: String = ""
	for p: String in ["systems/homeward_director.gd", "story/cradle_answers.gd", "story/homecoming.gd", "ui/system_map.gd", "ui/telescope_view.gd", "systems/codex.gd"]:
		code += FileAccess.get_file_as_string("res://" + p)
	var species: Array = Economy.read_json("res://data/plants.json").get("species", []).map(func(s: Dictionary) -> String: return str(s["id"]))
	var relics: Array = (load("res://systems/field_relics.gd") as GDScript).call("catalog").map(func(r: Dictionary) -> String: return str(r["id"]))
	var laid: Array[String] = _landmarks_laid()
	var animals: String = ""
	for f: String in DirAccess.get_files_at("res://data"):
		if f.begins_with("fauna") and f.ends_with(".json"):
			animals += FileAccess.get_file_as_string("res://data/" + f)
	for pid: String in PLANETS:
		for f: String in ["life", "fauna"]:
			var own: String = "res://data/planets/%s/%s.json" % [pid, f]
			animals += FileAccess.get_file_as_string(own) if FileAccess.file_exists(own) else ""
	var hidden: Array = Codex.cfg()["categories"].filter(func(c: Dictionary) -> bool: return bool(c.get("hide", false))).map(func(c: Dictionary) -> String: return str(c["id"]))
	for e: Dictionary in Codex.shown():
		var id: String = str(e["id"])
		var ok: bool = false
		match str(e["cat"]):
			"junk": ok = float(Economy.junk_types[id].get("weight", 1.0)) > 0.0
			"plants": ok = id in species
			"robots": ok = Economy.robots.has(id)
			"shards": ok = true  # one hex each (story/shards.gd)
			"landmarks": ok = id in laid
			"relics": ok = id in relics
			"homeward": ok = docs.has(id) or code.contains("homeward:" + id) or id == Homeward.GREEN_LOG or id == Homeward.ORBIT_LOG \
				or PLANETS.any(func(p: String) -> bool: return id in [p + "_half", p + "_restored"])
			"animals": ok = animals.contains("\"%s\"" % id)
			"sightings": ok = code.contains("sightings:")
			_: ok = str(e["cat"]) in hidden
		assert_true(ok, "%s can be unlocked" % e["key"])


func test_pages_nothing_unlocks_are_not_counted() -> void:
	var some: int = 0
	for c: Dictionary in Codex.categories():
		if not bool(c.get("hide", false)):
			some += Codex.total(str(c["id"]))
	assert_eq(Codex.total(), some)


func test_one_built_robot_opens_its_page() -> void:
	var w := Yard.new()
	add_child_autofree(w)
	w.fleet = Built.new()
	w.add_child(w.fleet)
	assert_eq(Codex.scan(w), ["robots:haulbug"] as Array[String])
	assert_eq(int((Achievements.def("robot_types")["cond"] as Dictionary)["target"]), Economy.robot_order.size())


func test_a_landmark_gone_with_its_trash_counts_as_seen() -> void:
	var w := Yard.new()
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.field = HexField.new(2, 3.2, 1)
	var far := Vector3(500, 0, 0)
	w.field.landmarks = [{"model": "electric_stove", "pos": far, "junk": true, "gone": true, "hex": 0}, {"model": "Barrel_01", "pos": far, "junk": true, "hex": 0},
		{"model": "propane_tank", "pos": far, "junk": true, "gone": true, "hex": 1}] as Array[Dictionary]
	w.field.hex_clean.resize(2)
	w.field.hex_clean[0] = 1
	w.field.hex_clean[1] = 0  # gone for an outpost's ground: the hex is still to be cleaned
	assert_eq(Codex.scan(w), ["landmarks:electric_stove"] as Array[String])


func test_the_answers_pages_come_back_after_a_quit() -> void:
	Homeward.state()["answered"] = true
	Codex.scan()
	var ok: bool = Codex.is_unlocked("homeward:charter") and Codex.is_unlocked("homeward:buried_worlds")
	Homeward.state()["answered"] = false
	assert_true(ok)


func test_a_shard_page_holds_its_text() -> void:
	for s: Dictionary in Economy.read_json("res://data/shards.json")["shards"]:
		assert_true(str(Codex.entry("shards:" + str(s["id"]))["desc"]).ends_with("\n\n" + tr(str(s["body"]))), str(s["id"]))


func test_every_keepsake_is_whole_and_has_its_place() -> void:
	var ids: Dictionary = {}
	for pid: String in Treasures.planets():
		for d: Dictionary in Treasures.all(pid):
			var id: String = str(d.get("id", ""))
			assert_false(ids.has(id), "%s is there once" % id)
			ids[id] = true
			for key: String in ["name", "note", "hint", "kind"]:
				assert_ne(str(d.get(key, "")), "", "%s has a %s" % [id, key])
			var from_crew: bool = d in Treasures.crew(pid)  # robots turn these up anywhere; the shelf keeps them, not the Museum
			if from_crew:
				assert_between(float(d.get("at", -1.0)), 0.001, 0.999, "%s turns up while %s is being cleaned" % [id, pid])
			else:
				assert_between(int(d.get("site", -1)), 0, SphereWork.hub_count(pid) - 1, "%s lies at a base of %s" % [id, pid])
				assert_false(Museum.exhibit(id).is_empty(), "%s has a place in the Museum" % id)
			var n: Node3D = TreasureProps.build(str(d.get("kind", "")))
			assert_false(n.find_children("*", "MeshInstance3D", true, false).is_empty(), "%s has a model" % id)
			n.free()


func test_every_exhibit_has_a_source() -> void:
	var seen: Dictionary = {}
	var eggs: Array = Codex.egg_defs().map(func(e: Dictionary) -> String: return str(e["id"]))
	var relics: Array = Homeward.planets().map(func(p: Dictionary) -> String: return str(p.get("relic", "")))
	for x: Dictionary in Museum.exhibits():
		var id: String = str(x["id"])
		var ref: String = str(x.get("ref", ""))
		assert_false(seen.has(id), "%s stands there once" % id)
		seen[id] = true
		var ok: bool = false
		match str(x["kind"]):
			"treasure": ok = not Treasures.def(id).is_empty()
			"egg", "egg_parts": ok = ref in eggs
			"relic": ok = ref in relics
			"flag": ok = ref != ""
			_: ok = Museum.progress(x).y > 0
		assert_true(ok, "%s can be filled" % id)


class Yard extends Node:
	var fleet: Fleet
	var patch: Node3D
	var field: HexField
	var orbit: Node


class Built extends Fleet:
	func _ready() -> void:
		set_process(false)

	func count(type_id: String) -> int:
		return 1 if type_id == "haulbug" else 0

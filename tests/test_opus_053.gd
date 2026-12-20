extends GutTest
## [O053] Retained objects across repeated flights (docs/opus/O053.md). Production calls only.
##
## Three caches outlive the scene that filled them, keyed by the RID of a mesh that is made again
## on every planet load: AssetLib._lite_by_rid (Verdance: 76 light meshes, about 5 MB of arrays, per
## visit), LumiLod._coarse_cache (4 meshes per planet load) and Settings.bind_text's bindings (10 per
## planet load, two autoload listeners each). These tests show each one with a short sequence. On the
## base (no fix) they assert that the leak is there and mark themselves pending; with the proposed
## diff (O053.md) applied they assert that it is gone.

const S := preload("res://systems/opus/o053/retain_sampler.gd")


## A mesh heavy enough that AssetLib.lite makes a lighter copy (no importer LODs: it makes them).
func _heavy_mesh() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radial_segments = 48
	sm.rings = 24
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.get_mesh_arrays())
	return am


## Whether the proposed diff is in: its new static var (on the script) or member (on an autoload).
func _fixed(script: Script, var_name: String) -> bool:
	if script.get(var_name) != null:
		return true
	for p: Dictionary in script.get_script_property_list():
		if p["name"] == var_name:
			return true
	return false


# --- the probe's own arithmetic ------------------------------------------------------------------

func test_fit_reads_a_steady_climb() -> void:
	var f: Dictionary = S.fit([10, 12, 14, 16, 18])
	assert_almost_eq(float(f["slope"]), 2.0, 1e-6)
	assert_almost_eq(float(f["intercept"]), 10.0, 1e-6)
	assert_almost_eq(float(f["max_resid"]), 0.0, 1e-6)
	assert_almost_eq(float(S.fit([5, 5, 5])["slope"]), 0.0, 1e-9, "flat is flat")


func test_deltas_and_climbers() -> void:
	var d: Array = S.hist_delta({"a": 1, "b": 5}, {"a": 4, "c": 1})
	assert_eq(d[0], ["b", -5], "largest change first")
	assert_true(d.has(["a", 3]) and d.has(["c", 1]))
	var ser: Array = [{"h": {"x": 1, "y": 3}}, {"h": {"x": 2, "y": 2}}, {"h": {"x": 4, "y": 5}}]
	assert_eq(S.monotone_climbers(ser, "h"), [["x", 1, 4]], "only a key that rises every time")


func test_sampler_reads_the_live_tree() -> void:
	var s: Dictionary = S.sample(get_tree(), "t")
	assert_gt(int(s["objects"]), 0)
	assert_gt(int(s["tree_total"]), 0)
	assert_true((s["autoload_listeners"] as Dictionary).has("Settings"), "autoload listeners are counted")


# --- AssetLib.lite --------------------------------------------------------------------------------

func test_lite_mesh_cache_lets_go_when_its_source_is_gone() -> void:
	var budget := 211  # a budget no game caller uses: these keys are ours
	var src: ArrayMesh = _heavy_mesh()
	var key1: String = "%d@%d" % [src.get_rid().get_id(), budget]
	var light: Mesh = AssetLib.lite(src, budget)
	assert_ne(light, src, "the source is heavy enough to get a light copy")
	assert_true(AssetLib._lite_by_rid.has(key1))
	assert_eq(AssetLib.lite(src, budget), light, "a second call is a cache hit")
	light = null
	src = null  # a scene that loaded this mesh from its file is gone: nothing else holds it
	var src2: ArrayMesh = _heavy_mesh()  # the next load of that file: a new mesh, a new RID
	var key2: String = "%d@%d" % [src2.get_rid().get_id(), budget]
	AssetLib.lite(src2, budget)
	assert_ne(key1, key2, "the reloaded source has a key of its own: the old one can never be hit")
	if _fixed(load("res://art/asset_lib.gd"), "_lite_src"):
		assert_false(AssetLib._lite_by_rid.has(key1), "the dead source's light mesh is let go")
	else:
		assert_true(AssetLib._lite_by_rid.has(key1), "base: the dead source's light mesh stays (the leak)")
		pending("O053: AssetLib._lite_by_rid keeps a light mesh per dead source RID (diff in docs/opus/O053.md)")
	AssetLib._lite_by_rid.erase(key1)
	AssetLib._lite_by_rid.erase(key2)
	if _fixed(load("res://art/asset_lib.gd"), "_lite_src"):
		(load("res://art/asset_lib.gd") as Script).get("_lite_src").erase(key1)
		(load("res://art/asset_lib.gd") as Script).get("_lite_src").erase(key2)


func test_lite_cache_hit_still_works_for_a_live_source() -> void:
	var budget := 213
	var src: ArrayMesh = _heavy_mesh()
	var a: Mesh = AssetLib.lite(src, budget)
	var other: ArrayMesh = _heavy_mesh()
	AssetLib.lite(other, budget)  # an insert (and with the fix, a prune) in between
	assert_eq(AssetLib.lite(src, budget), a, "a source that is still alive keeps its light mesh")
	for m: Mesh in [src, other]:
		var k: String = "%d@%d" % [m.get_rid().get_id(), budget]
		AssetLib._lite_by_rid.erase(k)
		if _fixed(load("res://art/asset_lib.gd"), "_lite_src"):
			(load("res://art/asset_lib.gd") as Script).get("_lite_src").erase(k)


# --- Settings.bind_text ---------------------------------------------------------------------------

func test_bind_text_lets_go_of_a_freed_control() -> void:
	var base_changed: int = Settings.changed.get_connections().size()
	var base_dev: int = Settings.input_device_changed.get_connections().size()
	var gone := Label.new()
	Settings.bind_text(gone, func() -> String: return "a")
	assert_eq(gone.text, "a", "the text is set at once")
	gone.free()  # its scene went (a planet trip); no settings or device change since
	var kept := Label.new()
	add_child_autofree(kept)
	Settings.bind_text(kept, func() -> String: return "b")
	var now_changed: int = Settings.changed.get_connections().size() - base_changed
	var now_dev: int = Settings.input_device_changed.get_connections().size() - base_dev
	if _fixed(load("res://autoload/Settings.gd"), "_text_refs"):
		assert_eq(now_changed, 1, "only the live label's binding listens to Settings.changed")
		assert_eq(now_dev, 1, "only the live label's binding listens to input_device_changed")
	else:
		assert_eq(now_changed, 2, "base: the freed label's binding still listens (the leak)")
		assert_eq(now_dev, 2)
		pending("O053: Settings.bind_text keeps a freed control's binding until the next settings/device change")


# --- LumiLod._coarse ------------------------------------------------------------------------------

func test_lumi_coarse_cache_lets_go_of_a_dead_rig_mesh() -> void:
	var rig := _heavy_mesh()
	var key1: String = "%d:%d" % [rig.get_rid().get_id(), 0]
	var c1: Mesh = LumiLod._coarse(rig, 0)
	assert_not_null(c1)
	assert_eq(LumiLod._coarse(rig, 0), c1, "cache hit for the same rig mesh")
	c1 = null
	rig = null  # the planet scene (and Lumi's rig in it) went
	var rig2 := _heavy_mesh()
	var key2: String = "%d:%d" % [rig2.get_rid().get_id(), 0]
	LumiLod._coarse(rig2, 0)
	if _fixed(load("res://planet/lumi_lod.gd"), "_coarse_src"):
		assert_false(LumiLod._coarse_cache.has(key1), "the dead rig mesh's coarse copy is let go")
	else:
		assert_true(LumiLod._coarse_cache.has(key1), "base: the dead rig mesh's coarse copy stays (the leak)")
		pending("O053: LumiLod._coarse_cache keeps a coarse mesh per dead rig mesh RID")
	LumiLod._coarse_cache.erase(key1)
	LumiLod._coarse_cache.erase(key2)
	if _fixed(load("res://planet/lumi_lod.gd"), "_coarse_src"):
		(load("res://planet/lumi_lod.gd") as Script).get("_coarse_src").erase(key1)
		(load("res://planet/lumi_lod.gd") as Script).get("_coarse_src").erase(key2)

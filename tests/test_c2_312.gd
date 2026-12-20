extends GutTest
## [C312] Cache growth or leaked references: the per-entry audit (systems/claude2/c311/census.gd
## audit_value / cache_audit) and the verdict over identical loops (tools/claude2/c311/runner.gd
## cache_verdicts), checked on hand-made containers and on two production caches whose behaviour is
## known: AssetLib._lite_by_rid (a leak at the base, opus/O053 5fee6148 item 1) and KitMesh-like
## caches keyed by data (a cache: the same key is hit again). docs/claude2/C311.md section C312.

const C := preload("res://systems/claude2/c311/census.gd")
const R := preload("res://tools/claude2/c311/runner.gd")


func _heavy_mesh() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radial_segments = 48
	sm.rings = 24
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.get_mesh_arrays())
	return am


func test_audit_counts_freed_objects_as_dead() -> void:
	var a := Node.new()
	var b := Node.new()
	add_child(b)
	var d: Dictionary = {a: 1, b: 2, "k": a.get_instance_id()}
	a.free()
	var r: Array = C.audit_value(d)
	assert_eq(r[0], 3, "three entries")
	assert_eq(r[1], 2, "a freed key and a dead id value are dead; the live node is not")
	b.free()
	assert_eq(C.audit_value([b])[1], 1, "a freed node in an Array is dead")
	assert_eq(C.audit_value([42, 7]), [2, 0, 0], "small ints are counts, never read as ids")
	assert_eq(C.audit_value({}), [], "empty containers are not listed")


func test_audit_counts_values_held_only_by_the_container() -> void:
	var held := RefCounted.new()
	var d: Dictionary = {"mine": held, "only": RefCounted.new(), "res": Resource.new()}
	var r: Array = C.audit_value(d)
	assert_eq(r[0], 3)
	assert_eq(r[1], 0)
	assert_eq(r[2], 2, "the two values nothing else holds; the one this test also holds is not counted")


func test_verdicts_tell_cache_from_leak() -> void:
	var ser: Array = []
	for i: int in 6:
		ser.append({"cache": {
			"Saturating.cache": [10 + mini(i, 2) * 5, 0, 3],
			"Dead.refs": [4 + i * 2, i * 2, 0],
			"Rid.keyed": [30 + i * 76, 0, 30 + i * 76],
			"Fresh.keys": [5 + i, 0, 0],
			"Steady": [9, 0, 0],
		}})
	var v: Dictionary = R.cache_verdicts(ser)
	assert_eq(v["Saturating.cache"]["verdict"], "cache")
	assert_eq(v["Dead.refs"]["verdict"], "leak")
	assert_eq(v["Rid.keyed"]["verdict"], "leak (values held only here)")
	assert_eq(v["Fresh.keys"]["verdict"], "leak?")
	assert_false(v.has("Steady"), "flat containers are not listed")


## Production: AssetLib.lite keyed by the source mesh's RID. Each "identical loop" loads the same
## source again as a new object (what a scene reload does to a mesh from a scene file): at the base
## the cache gains an entry per loop that nothing else holds. A data-keyed cache read the same way
## (the same object again) does not grow: that is the difference the C312 verdict is built on.
func test_asset_lib_lite_grows_per_reload_but_not_per_reuse() -> void:
	var before: int = AssetLib._lite_by_rid.size()
	var same := _heavy_mesh()
	var e_same: Array = []
	for i: int in 5:
		AssetLib.lite(same, 200)
		e_same.append(AssetLib._lite_by_rid.size() - before)
	assert_eq(C.classify(e_same, 0.0), "flat", "the same source again is a cache hit: %s" % str(e_same))
	var e_new: Array = []
	var only: Array = []
	for i: int in 5:
		var src := _heavy_mesh()  # the same mesh loaded again: a new object, a new RID
		AssetLib.lite(src, 200)
		src = null
		e_new.append(AssetLib._lite_by_rid.size() - before)
		only.append(int(C.audit_value(AssetLib._lite_by_rid)[2]))
	gut.p("C312 AssetLib._lite_by_rid: same source %s, reloaded source %s, held only by the cache %s" % [str(e_same), str(e_new), str(only)])
	var c := C.classify(e_new, 0.0)
	var names: Array = (load("res://art/asset_lib.gd") as Script).get_script_property_list().map(func(p: Dictionary) -> String: return p["name"])
	if "_lite_src" in names:
		assert_ne(c, "linear", "with O053's diff the cache stays bounded")
	else:
		assert_eq(c, "linear", "base 6762a03: one entry per reload (O053 item 1)")
		assert_eq(C.classify(only, 0.0), "linear", "and each new entry is held by nothing but the cache")

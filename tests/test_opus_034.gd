extends GutTest
## O034 (docs/opus/O034.md): junk laid before a building's footprint joins the keep-out stays
## inside the building, out of Lumi's reach but still counted. Unit-scale reproduction of what
## tools/opus/o034/bury_probe.gd measures on the real planets (Verdance lay-first: 129 cells
## that can never finish), and of the existing mechanism the proposed fix reuses.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


## A field whose keep-out is a fresh YardKeepOut (no start yard), and the cell under test laid.
func _world() -> Array:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	var ko := YardKeepOut.new()
	ko.radius = _grid.radius_m
	ko.xf_inv = Transform3D(Basis.IDENTITY, Vector3(1e6, 1e6, 1e6))  # no start yard anywhere near
	f.keep_out = ko.blocks
	f.leftover_from = 0.8
	# As in the game (HexLeftovers.findable): a piece inside a building is one Lumi can't find.
	f.leftover_check = func(pid: int) -> bool: return not ko.in_building(f.piece_pos[pid].normalized())
	var c: int = _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	f.materialize(c)
	return [f, ko, c]


## A town building over the middle of cell c, added to the keep-out after the cell was laid (as
## VerdanceSite adds "town%d" / "outskirts%d" when the town finishes building).
func _add_building(ko: YardKeepOut, c: int) -> void:
	var ctr: Vector3 = _grid.centers[c]
	var xf := Transform3D(SphereGrid.frame(ctr), _terrain.ground(ctr))
	ko.add_world("town1", [[xf, Rect2(-2.5, -2.5, 5.0, 5.0)]])


func _inside(f: SphereField, ko: YardKeepOut, c: int) -> int:
	var n := 0
	for pid: int in f.pieces_in(c):
		if f.piece_alive[pid] == 1 and ko.blocks(f.piece_pos[pid].normalized()):
			n += 1
	return n


func _take_reachable(f: SphereField, ko: YardKeepOut, c: int) -> void:
	for pid: int in f.pieces_in(c):
		if f.piece_alive[pid] == 1 and not ko.in_building(f.piece_pos[pid].normalized()):
			f.remove_piece(pid)


func test_footprint_after_lay_buries_counted_junk() -> void:
	var w := _world()
	var f: SphereField = w[0]
	var ko: YardKeepOut = w[1]
	var c: int = w[2]
	assert_eq(_inside(f, ko, c), 0, "nothing in the keep-out before the building")
	_add_building(ko, c)
	var inside := _inside(f, ko, c)
	_take_reachable(f, ko, c)
	var done: bool = f.hex_clean[c] == 1 or f.check_clean(c)
	print("[o034] unit: %d pieces inside the new footprint; Lumi takes the rest: removed %.2f (rule %.2f), clean %s" % [inside, f.removed_fraction(c), f.leftover_from, str(done)])
	assert_gt(inside, 0, "pieces laid before the footprint lie inside it")
	assert_false(done, "with that much of the cell inside the building, it can never finish by hand")


func test_late_sweep_frees_the_cell() -> void:
	var w := _world()
	var f: SphereField = w[0]
	var ko: YardKeepOut = w[1]
	var c: int = w[2]
	_add_building(ko, c)
	var r: Array = f.relocate_blocked(c)  # what OrbitSites._sweep_late_keep_out does per cell
	assert_eq(_inside(f, ko, c), 0, "moved off or dropped")
	_take_reachable(f, ko, c)
	var done: bool = f.hex_clean[c] == 1 or f.check_clean(c)
	print("[o034] unit: relocate moved %d, dropped %d; Lumi takes all: clean %s" % [(r[0] as PackedInt32Array).size(), (r[1] as PackedInt32Array).size(), str(done)])
	assert_true(done)


## The proposed fix: OrbitSites sweeps a hub town's cells once SiteManager says it is built.
## Pending until the diff in docs/opus/O034.md is applied.
func test_orbit_sites_sweeps_when_a_town_is_built() -> void:
	var src: String = FileAccess.get_file_as_string("res://planet/sites/orbit_sites.gd")
	if not src.contains("site_built.connect(_on_site_built_keep_out)"):
		pending("O034: OrbitSites does not sweep junk off a hub town's footprints when it is built (diff in docs/opus/O034.md)")
		return
	var os_script: Script = load("res://planet/sites/orbit_sites.gd")
	assert_true(os_script.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "_on_site_built_keep_out"))

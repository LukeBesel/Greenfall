extends GutTest
## The field keeps the number of land cells off hub ground itself (junk_hex_count). The album asks
## for it (systems/extras/album.gd) instead of counting the whole planet.


class Globe extends Node3D:
	var field: SphereField


func _counted(f: SphereField) -> int:
	var n: int = 0
	for h: int in f.hex_count():
		if f.hex_water[h] == 0 and f.hex_hub[h] == 0:
			n += 1
	return n


func test_the_field_counts_the_land_off_hub_ground() -> void:
	var grid := SphereGrid.for_hex_size(7, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	for c: int in range(0, 4000, 7):
		cells.set_state(c, 5)  # water
	for c: int in range(0, 4000, 11):
		cells.set_flag(c, SphereCells.F_HUB)
	var globe := Globe.new()
	add_child_autofree(globe)
	globe.field = SphereField.new(grid, SphereTerrain.new(grid, 4471), cells, 4471)
	var f: SphereField = globe.field
	assert_eq(f.junk_hex_count, _counted(f), "a new field")
	assert_lt(f.junk_hex_count, grid.cell_count() - 500)
	var sm: SiteManager = autofree(SiteManager.new())
	sm.globe = globe
	sm.cells = cells
	var was: int = f.junk_hex_count
	for c: int in range(5000, 5040):  # a town is built: its ground is nobody's to clean
		sm._clear_cell(c)
	for c: int in [0, 7, 11, 5000]:  # water, water, a hub, one of the forty again
		sm._clear_cell(c)
	assert_eq(f.junk_hex_count, was - 40)
	assert_eq(f.junk_hex_count, _counted(f), "after a town is built")

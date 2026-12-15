extends GutTest

const Bugs := preload("res://planet/sites/scrap_beetles.gd")


class Yard extends Node3D:
	var hud: HUD

	func any_modal_open() -> bool:
		return false


func test_last_dirty_cell_and_last_hit_orders() -> void:
	var snapshot := GameState.to_dict().duplicate(true)
	for cleanup_first in [true, false]:
		GameState.new_game()
		var b := Bugs.new()
		add_child_autofree(b)
		b.set_physics_process(false)
		b.lumi = Patch.new()
		add_child_autofree(b.lumi)
		b.lumi.set_physics_process(false)
		b.lumi.cine_hold = false
		b.sites = autofree(OrbitSites.new())
		b.sites.sm = autofree(SiteManager.new())
		var so: SliceOrbit = autofree(SliceOrbit.new())
		b.sites.so = so
		so.cam = autofree(SphereCam.new())
		so.w = autofree(Yard.new())
		so.globe = autofree(OrbitPlanet.new())
		var cells := SphereCells.new(2)
		so.globe.cells = cells
		cells.set_junk(0, 0.0)
		b._model()
		b.cell = 1
		b._impact(Vector3.ZERO)
		b._flight = 0.999
		assert_eq(cells.clean_fraction(), 0.5)
		var parts := GameState.get_currency("parts").to_float()
		if cleanup_first:
			cells.set_junk(1, 0.0)
		b._physics_process(1.0 / 60.0)
		if not cleanup_first:
			assert_eq(cells.clean_fraction(), 0.5)
			assert_true(cells.is_dirty(1))
			cells.set_junk(1, 0.0)
		assert_eq(cells.clean_fraction(), 1.0)
		var reward := GameState.get_currency("parts").to_float() - parts
		print("F190 cleanup_first=", cleanup_first, " fraction=", cells.clean_fraction(), " parts=", reward)
		# Characterize current behavior. After integration expect REWARD in both orders.
		assert_eq(reward, 0.0 if cleanup_first else float(Bugs.REWARD))
	GameState.from_dict(snapshot)

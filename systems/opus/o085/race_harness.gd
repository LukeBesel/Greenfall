extends RefCounted
## O085 harness: the real Patch (held scoop or Auto Collect, Magnet Arm on)
## and a real SphereCrew Scoopie working the same materialized cell of one
## real SphereField, stepped in the same frame in either order.
##
## Only pass-through wrappers are added, to keep an independent ledger:
##  - LedgerField logs every remove_piece / bite with the actor that called it
##    (all logic is SphereField's own);
##  - Yard reproduces OrbitSlice.collect_piece / piece_bitten / on_hex_clean
##    (scenes/slice_orbit.gd) on the shared field and cells, and the
##    orbit_crews.gd hookup crew.cell_cleaned -> on_hex_clean;
##  - Collector counts Patch._take_piece calls and the Part rolls made at
##    arrival (_maybe_salvage_part) instead of rolling random Parts.


class LedgerField extends SphereField:
	var actor := "?"
	var removed := {}  # pid -> [actor, vol at removal]
	var bites: Array = []  # [actor, pid, vol]
	var dup_remove := 0

	func _init(g: SphereGrid, t: SphereTerrain, c: SphereCells, s: int) -> void:
		super(g, t, c, s)

	func remove_piece(pid: int) -> bool:
		if pid >= 0 and pid < piece_alive.size():
			if piece_alive[pid] == 1:
				removed[pid] = [actor, piece_vol[pid]]
			elif removed.has(pid):
				dup_remove += 1
		return super(pid)

	func bite(pid: int, max_vol: float = FLAT_BITE_VOL) -> float:
		var v := super(pid, max_vol)
		bites.append([actor, pid, v])
		return v


class Yard extends Node3D:
	var field: LedgerField
	var patch: Patch
	var events: Node
	var view: Node
	var clean_calls := {}  # cell -> [by_lumi count, crew count]
	var crew_hooked := false

	func apply_bale_bonus(info: Dictionary) -> Dictionary:
		return info

	func add_cube(cube: JunkCube) -> void:
		add_child(cube)

	func piece_transform(id: int) -> Transform3D:
		return field.piece_xf[id] if id < field.piece_xf.size() else Transform3D.IDENTITY

	func piece_mesh(_id: int) -> Mesh:
		return null

	func on_patch_take(_id: int, _vol: float) -> void:
		pass

	func move_piece(pid: int, pos: Vector3) -> void:
		field.piece_pos[pid] = pos
		var xf: Transform3D = field.piece_xf[pid]
		xf.origin = pos
		field.piece_xf[pid] = xf

	func salvage_materials(_kind: String, _vol: float) -> void:
		pass

	# OrbitPlanet.write_cell
	func write_cell(hid: int) -> void:
		var left: float = 1.0 - field.removed_fraction(hid)
		field.cells.set_junk(hid, left if field.hex_clean[hid] == 0 else 0.0)

	# OrbitSlice.collect_piece(pid, by_lumi = true) via slice.collect_lumi_piece
	func collect_lumi_piece(pid: int) -> void:
		var hid: int = field.piece_hex[pid]
		var became_clean: bool = field.remove_piece(pid)
		write_cell(hid)
		if became_clean:
			on_hex_clean(hid, true)

	func collect_piece(pid: int) -> void:
		var hid: int = field.piece_hex[pid]
		var became_clean: bool = field.remove_piece(pid)
		write_cell(hid)
		if became_clean:
			on_hex_clean(hid, false)

	# OrbitSlice.piece_bitten
	func piece_bitten(pid: int) -> void:
		var hid: int = field.piece_hex[pid]
		var became_clean: bool = field.check_clean(hid)
		write_cell(hid)
		if became_clean:
			on_hex_clean(hid, true)

	# The ledger-relevant part of OrbitSlice.on_hex_clean: state, first-clean
	# record and the hex_cleaned signal LumiLevel turns into XP.
	func on_hex_clean(hid: int, by_lumi: bool) -> void:
		if field.hex_water[hid] == 0:
			field.cells.set_state(hid, 1)
		var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
		var first: bool = not paid.has(str(hid))
		paid[str(hid)] = true
		GameState.orbit["hexes_paid"] = paid
		if first:
			GameState.inc_stat("hexes_cleaned")
		var row: Array = clean_calls.get(hid, [0, 0])
		row[0 if by_lumi else 1] += 1
		clean_calls[hid] = row
		EventBus.hex_cleaned.emit(hid, field.hex_center(hid), BigNum.from_float(0.0))


class HeldInput extends PlayerInput:
	var held := true

	func scoop_held() -> bool:
		return held


class Collector extends Patch:
	var takes := 0
	var rolls := 0

	func _take_piece(pid: int) -> void:
		takes += 1
		super(pid)

	func _maybe_salvage_part(_type_id: String) -> void:
		rolls += 1

extends "res://tools/fable/f196/bank_walk.gd"
## F197: the crew finishes the last block a bank transition needs while Lumi is at the
## bridge controls pressing the interact key. Everything is the game's own call:
##   crew finish  SphereCrew.work_cell(cell, left)  (pays through SliceOrbit.on_hex_clean)
##   press        SliceOrbit.try_interact(patch)    (what the interact key calls)
## A ledger of wallet, flags, stats and notices is read around each of them.

var toasts: Array[String] = []
var _listening: bool = false


func listen() -> void:
	if not _listening:
		_listening = true
		EventBus.toast.connect(func(text: String, _kind: String) -> void: toasts.append(text))


func patch() -> Patch:
	return world.get("patch") as Patch


func crew() -> SphereCrew:
	return orbit().crews.crew


## Puts Lumi at the bridge controls and waits until the game offers them.
func to_controls() -> bool:
	var t: Bellford = town()
	var at: Vector3 = t.bridge.repair_anchor.global_position
	var face: Vector3 = t.world_at(Vector2.ZERO) - at
	patch().place_on_sphere(at + at.normalized() * 0.3, face)
	for k: int in 6:
		await host.get_tree().physics_frame
	var ia: Interactables = world.get("interactables")
	return t._registered and ia.nearest(patch().global_position).get("node") == t.bridge.repair_anchor


func press() -> void:
	orbit().try_interact(patch())


func frames(n: int) -> void:
	for k: int in n:
		await host.get_tree().physics_frame


func parts() -> float:
	return GameState.get_currency("parts").to_float()


func cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## Sets the parts wallet to exactly `n`.
func set_parts(n: float) -> void:
	var have: float = parts()
	if n > have:
		GameState.add_currency("parts", BigNum.from_float(n - have))
	elif n < have:
		GameState.spend_all({"parts": have - n})


## The crew's finishing write on block c. Returns what it paid: {cubes, parts, counted}.
func crew_finish(c: int, left: float = 0.0) -> Dictionary:
	var c0: float = cubes()
	var p0: float = parts()
	var n0: int = int(GameState.stats.get("hexes_cleaned", 0))
	crew().work_cell(c, left)
	return {"cubes": cubes() - c0, "parts": parts() - p0, "counted": int(GameState.stats.get("hexes_cleaned", 0)) - n0}


func snap() -> Dictionary:
	var t: Bellford = town()
	return {"parts": parts(), "fixed_flag": Bellford.bridge_fixed(), "deck": t.bridge.fixed,
		"repairs": int(GameState.stats.get("bellford_bridge", 0)),
		"banks": bool(GameState.flags.get(Bellford.FLAG_BANKS, false)),
		"open_notes": toasts.count(TranslationServer.translate("Wend Bridge open. Your crew can cross now.")),
		"parts_notes": toasts.count(TranslationServer.translate("Rocket parts recovered from both banks.")),
		"west": t.totals.west.x, "east": t.totals.east.x}


## Cleans a bank quietly (no pay, as staging) until `count` blocks are clean.
func stage(bank: String, count: int) -> void:
	var order: PackedInt32Array = dirty_order(bank)
	var i: int = 0
	town()._measure()
	while int(town().totals[bank].x) < count and i < order.size():
		clean(order[i])
		i += 1
		town()._measure()


## The next block of a bank that still holds junk.
func next_block(bank: String) -> int:
	var order: PackedInt32Array = dirty_order(bank)
	return order[0] if not order.is_empty() else -1

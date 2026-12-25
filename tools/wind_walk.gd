extends "res://tools/ochre_signs_play.gd"
## Dev: what the storm does to Lumi's walk, with the real keys' way in: he walks 4 s against the wind, with it
## and across it, then stands; still air first. godot --headless --path . -- --planet-start=ochre
## --orbit-planet=ochre --orbit --no-intro --fresh --save-dir=NAME --weather-clean=0 --wind-walk


func _go() -> void:
	_world = get_parent()
	while Loader.busy():
		await get_tree().process_frame
	_lumi = _world.get("patch") as Patch
	var w := PlanetWeather.of(_world)
	var storm := w.get_node("WindStorm") as WindStorm
	await _seconds(3.0)
	var field := _world.get("field") as SphereField
	var at: Vector3 = _lumi.global_position
	for ring: int in 5:  # room to walk
		for k: int in 12:
			_sweep(field.hex_at(at + Vector3.RIGHT.rotated(_lumi.up(), TAU * k / 12.0).slide(_lumi.up()) * 9.0 * ring))
	for on: bool in [false, true]:
		w.hold("sand_drift" if on else "-", 0.0)
		await _seconds(1.0)
		var way: Vector3 = storm.blows if on else storm.weather.global_basis.x
		var side: Vector3 = _lumi.up().cross(way).normalized()
		for leg: Array in [["against", -way], ["with", way], ["across", side], ["standing", Vector3.ZERO]]:
			_lumi.call("place_on_sphere", at, _lumi.global_basis.z)
			_steer(leg[1])
			await _seconds(1.0)
			var from: Vector3 = _lumi.global_position
			await _seconds(3.0)
			var d: Vector3 = _lumi.global_position - from
			print("[wind-walk] %s, %s: %.2f m/s, sideways with the wind %.2f m/s" % ["storm" if on else "calm", leg[0], d.length() / 3.0, (d - (leg[1] as Vector3) * d.dot(leg[1])).dot(way) / 3.0])
	get_tree().quit()

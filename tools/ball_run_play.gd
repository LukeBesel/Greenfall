extends "res://tools/ochre_signs_play.gd"
## Dev: plays the ball run at Furnace Row (planet/planets/anvil/ball_run.gd) on foot, from an Anvil save:
## flies there, finds the lost ball, sets it under the magnet, sends it up once as the run was found,
## turns the chutes until all eight plates ring, and saves. Only the trash of the ball's own hex, or of
## one he is stuck at, is swept for him. Added by `--ball-run-play[=DIR]`; DIR (absolute) gets pictures.
##   godot --headless --path . -- --orbit --no-intro --hop-skip --rocket-tier=9 --save-dir=NAME --ball-run-play
## `[ball-run] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.
## With `--ball-run-kept` it only looks whether a save still has the finished run.

const BallRun := preload("res://planet/planets/anvil/ball_run.gd")

var _run: BallRun


func _go() -> void:
	tag = "[ball-run]"
	flag = "ball-run-play"
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_run = _world.find_child("BallRun", true, false) as BallRun
	if DevHooks.has("ball-run-kept"):
		_say("the run is finished in this save, the ball at its magnet", _run != null and _run.is_done() and _run.ball_is("home"))
		return _end()
	var sites: OrbitSites = OrbitSites.of(_world)
	_say("flown to Furnace Row", sites.purpose.site == BallRun.SITE or await sites.hop_to(BallRun.SITE))
	for k: int in 240:
		if _run != null and _run.yard != null and _run._todo.is_empty() and _run._state.has("spot"):
			break
		await _seconds(0.5)
	if _run == null or _run.yard == null or not _run._state.has("spot"):
		_say("the run has a place and the ball a hex", false)
		return _end()
	_say("the run stands %.0f m from Lumi, the ball lies %.0f m from the run" % [
		_run.place().origin.distance_to(_lumi.global_position), _run.spot_at().distance_to(_run.place().origin)], _run.ball_is("lost"))
	if not await _walk_to(_run.place() * Vector3(0, 0, BallRun.Track.HALF.y + 4.0)):
		return _end()
	await _seconds(1.0)
	await _picture("found")
	if not await _walk_to(_run.spot_at()):
		return _end()
	if not _run.spot_clean():
		await _press()
		_say("the ball stays while its hex is dirty", _run.ball_is("lost"))
		_sweep(int((_run._state["spot"] as Array)[3]))
	await _seconds(1.0)
	await _picture("ball")
	await _press()
	_say("Lumi has the ball", _run.ball_is("held"))
	if not await _walk_to(_spot(BallRun.Track.PAD)):
		return _end()
	await _picture("held")
	await _press()
	_say("the ball is under the magnet", _run.ball_is("home"))
	await _press()
	await _trip()
	_say("as it was found, the tune is not whole", not _run.is_done())
	var right: Array[int] = BallRun.Track.solution()
	for n: int in BallRun.Track.POSTS:
		if int((_run._state["turns"] as Array)[n]) == right[n]:
			continue
		if not await _walk_to(_spot(BallRun.Track.foot(n))):
			return _end()
		var others: Array = (_run._state["turns"] as Array).duplicate()
		var presses: int = 0
		while int((_run._state["turns"] as Array)[n]) != right[n] and presses < 12:
			await _press()  # on a busy computer one can go missing: he looks and presses again
			await _seconds(0.6)
			presses += 1
		others[n] = right[n]
		if presses >= 12:
			print("%s   %.1f m from the post, the prompt says '%s', carries %d" % [tag, _lumi.global_position.distance_to(_run._feet[n].global_position),
				str(_world.call("interact_prompt", _lumi)), _lumi.carried.size()])
		_say("chute %d is turned with %d presses, and no other" % [n + 1, presses], str(_run._state["turns"]) == str(others))
	var had: float = _money()
	if not await _walk_to(_spot(BallRun.Track.PAD)):
		return _end()
	await _press()
	await _seconds(6.0)
	await _picture("trip")
	await _trip()
	await _seconds(6.0)
	_say("all eight ring: money %.0f before, %.0f after" % [had, _money()], _run.is_done() and _money() > had)
	await _picture("done")
	_say("%d hexes swept for him" % _swept, true)
	SaveManager.save_game(true, true)
	_end()


func _money() -> float:
	return (GameState.currencies["cubes"] as BigNum).to_float() if GameState.currencies.get("cubes") is BigNum else 0.0


## Beside a post or the pad: a step towards the front, where he can reach its foot.
func _spot(at: Vector2) -> Vector3:
	return _run.place() * Vector3(at.x, _run.ground_y(at.x, at.y), at.y + 0.9)


## Until the ball rests under the magnet again.
func _trip() -> void:
	_say("the ball goes up", _run.ride.at != BallRun.Ride.REST)
	for k: int in 240:
		if _run.ride.at == BallRun.Ride.REST:
			break
		await _seconds(0.5)
	_say("and comes home, %d plates rang" % _run.ride.rung.size(), _run.ride.at == BallRun.Ride.REST)

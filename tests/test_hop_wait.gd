extends GutTest
## A flight waits under a full veil for the destination town. That wait has to end: a town taken away
## mid-build, or one whose build never finishes, left the veil up, the controls gone and saves blocked.

var _back := false


func _wait(hop: HubHop, p: SitePrefab, max_ms: int) -> void:
	_back = false
	await hop.town_ready(p, max_ms)
	_back = true


func _hop() -> HubHop:
	return add_child_autofree(HubHop.new())


func test_a_town_taken_away_mid_build_does_not_hold_the_flight() -> void:
	var p := SitePrefab.new()
	add_child(p)
	_wait(_hop(), p, 60000)
	await wait_process_frames(3)
	assert_false(_back, "still building")
	p.queue_free()
	await wait_process_frames(4)
	assert_true(_back, "the flight goes on")


func test_a_build_that_never_ends_does_not_hold_the_flight() -> void:
	var p: SitePrefab = add_child_autofree(SitePrefab.new())
	_wait(_hop(), p, 200)
	await wait_seconds(0.5)
	assert_true(_back, "the flight goes on")


func test_the_flight_goes_on_once_the_town_stands() -> void:
	var p: SitePrefab = add_child_autofree(SitePrefab.new())
	_wait(_hop(), p, 60000)
	await wait_process_frames(3)
	assert_false(_back, "still building")
	p.is_built = true
	p.rebuilt.emit()
	await wait_process_frames(3)
	assert_true(_back)

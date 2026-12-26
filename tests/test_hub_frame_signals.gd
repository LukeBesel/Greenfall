extends GutTest
## A hop replaces the hub's hosts immediately. Send events before the
## previous hosts' queue_free runs, while a stale listener would still fire.


class Finds extends EasterEggs:
	var scans := 0
	var scoops := 0

	func _refresh_visibility() -> void:
		scans += 1

	func _on_scooped(_type_id: String, _pos: Vector3) -> void:
		scoops += 1


var _frame: HubFrame


func before_each() -> void:
	_frame = HubFrame.new()
	add_child_autofree(_frame)
	_frame.set_process(false)
	_frame.so = autofree(SliceOrbit.new())
	_frame.so.globe = autofree(OrbitPlanet.new())
	for i: int in 2:
		_frame.so.globe.sites.append({"transform": Transform3D(Basis(), Vector3.RIGHT * i)})


func _eggs(f: HubFrame, _site: int) -> Node:
	var eggs := Finds.new()
	f.add_child(eggs)
	eggs.set_process(false)
	eggs._watch_field()
	return eggs


## Dispatch the registered callbacks of the test hosts only. A global
## scoop would also play a sound and a clean hex could spend a story beat.
func _send(event: Signal, visits: Array, args: Array) -> void:
	for link: Dictionary in event.get_connections():
		var receive: Callable = link["callable"]
		if receive.get_object() in visits:
			receive.callv(args)


func test_three_hub_visits_only_rescan_the_live_finds() -> void:
	var visits: Array = []
	_frame.host("EasterEggs", _eggs)
	for i: int in 3:
		_frame._set_hub(i % 2)
		visits.append(_frame.node("EasterEggs") as Finds)
		_send(EventBus.hex_cleaned, visits, [i, Vector3.ZERO, BigNum.zero()])
		_send(EventBus.junk_scooped, visits, ["metal", Vector3.ZERO])
	_frame._set_hub(-1)
	_send(EventBus.hex_cleaned, visits, [0, Vector3.ZERO, BigNum.zero()])
	_send(EventBus.junk_scooped, visits, ["metal", Vector3.ZERO])
	for eggs: Finds in visits:
		assert_eq(eggs.scans, 2, "initial placement and one live cleanup")
		assert_eq(eggs.scoops, 1, "only the scoop during that visit")
	await get_tree().process_frame  # flush the three queued hosts

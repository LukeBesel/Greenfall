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


class Wildlife extends Fauna:
	var plans := 0
	var shots := 0
	var repairs := 0

	func _plan_sooner() -> void:
		plans += 1
		super()

	func _on_photo(_path: String) -> void:
		shots += 1

	func _on_block_repaired(key: Vector2i) -> void:
		repairs += 1
		super(key)


var _frame: HubFrame
var _previous_crew: SphereCrew


func before_each() -> void:
	_previous_crew = SphereCrew.active
	_frame = HubFrame.new()
	add_child_autofree(_frame)
	_frame.set_process(false)
	_frame.so = autofree(SliceOrbit.new())
	_frame.so.globe = autofree(OrbitPlanet.new())
	for i: int in 2:
		_frame.so.globe.sites.append({"transform": Transform3D(Basis(), Vector3.RIGHT * i)})


func after_each() -> void:
	SphereCrew.active = _previous_crew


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


func _crew_finds(f: HubFrame, _site: int) -> Node:
	var finds := CrewFinds.new()
	f.add_child(finds)
	finds.set_process(false)
	finds.frame_cells = PackedInt32Array([1, 2, 3, 4])
	finds._gap = 0.0
	finds._connect_crew()
	return finds


func test_three_hub_visits_drop_the_previous_cell_listener() -> void:
	var crew: SphereCrew = autofree(SphereCrew.new())
	SphereCrew.active = crew
	var visits: Array[CrewFinds] = []
	_frame.host("CrewFinds", _crew_finds)
	for i: int in 3:
		_frame._set_hub(i % 2)
		visits.append(_frame.node("CrewFinds") as CrewFinds)
		assert_eq(crew.cell_cleaned.get_connections().size(), 1)
		crew.cell_cleaned.emit(i + 1)
	_frame._set_hub(-1)
	assert_eq(crew.cell_cleaned.get_connections().size(), 0)
	crew.cell_cleaned.emit(4)
	for i: int in visits.size():
		assert_eq(visits[i]._fresh, [i + 1], "only the hex cleaned during this visit")
	SphereCrew.active = _previous_crew
	await get_tree().process_frame


func test_crew_change_releases_the_previous_source_even_if_it_survives() -> void:
	var first: SphereCrew = autofree(SphereCrew.new())
	var second: SphereCrew = autofree(SphereCrew.new())
	SphereCrew.active = first
	_frame.host("CrewFinds", _crew_finds)
	_frame._set_hub(0)
	var finds := _frame.node("CrewFinds") as CrewFinds
	first.cell_cleaned.emit(1)
	SphereCrew.active = second
	finds._connect_crew()
	first.cell_cleaned.emit(4)
	second.cell_cleaned.emit(2)
	SphereCrew.active = first
	finds._connect_crew()
	finds._connect_crew()
	first.cell_cleaned.emit(3)
	second.cell_cleaned.emit(4)
	assert_eq(finds._fresh, [1, 2, 3])
	SphereCrew.active = null
	finds._connect_crew()
	assert_eq(first.cell_cleaned.get_connections().size(), 0)
	assert_eq(second.cell_cleaned.get_connections().size(), 0)


func _wildlife(f: HubFrame, _site: int, photo: PhotoMode, town: TownLife) -> Node:
	var animals := Wildlife.new()
	f.add_child(animals)
	animals.set_process(false)
	animals._watch_yard(photo)
	animals.bind_town(town)
	return animals


func test_three_hub_visits_only_the_current_animals_respond() -> void:
	var photo: PhotoMode = autofree(PhotoMode.new())
	var town: TownLife = autofree(TownLife.new())
	var visits: Array = []
	_frame.host("Fauna", _wildlife.bind(photo, town))
	for i: int in 3:
		_frame._set_hub(i % 2)
		var live := _frame.node("Fauna") as Wildlife
		visits.append(live)
		live._plan_t = 2.5
		_send(EventBus.hex_level_changed, visits, [i, 1])
		assert_eq(live._plan_t, 0.4)
		live._plan_t = 2.5
		_send(EventBus.hex_cleaned, visits, [i, Vector3.ZERO, BigNum.zero()])
		assert_eq(live._plan_t, 0.4)
		photo.captured.emit("yard.png")
		town.block_repaired.emit(Vector2i.ZERO)
		assert_eq(live._plan_t, 0.2)
	_frame._set_hub(-1)
	_send(EventBus.hex_level_changed, visits, [0, 1])
	_send(EventBus.hex_cleaned, visits, [0, Vector3.ZERO, BigNum.zero()])
	photo.captured.emit("away.png")
	town.block_repaired.emit(Vector2i.ZERO)
	for animals: Wildlife in visits:
		assert_eq(animals.plans, 2, "one level change and one clean hex")
		assert_eq(animals.shots, 1)
		assert_eq(animals.repairs, 1)
	await get_tree().process_frame

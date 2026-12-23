extends GutTest
## The auto-baler lands on open ground: the clean hex nearest the junk front can have its centre
## inside a house or on a prop (268 of 950 start-region hexes), and the press was put there.
## The run in the real town: `-- --fresh --orbit --no-intro --baler-spot` (tools/baler_spot.gd).


func test_the_nearest_spot_is_skipped_when_it_is_not_open() -> void:
	var house := Vector3(-0.8, 0, -24.3)
	var street := Vector3(-16.3, 0, -19.9)
	var far := Vector3(40, 0, 40)
	var cands: Array = [[900.0, far], [4.0, house], [25.0, street]]
	var got: Vector3 = Stations.pick_open(cands, func(lp: Vector3) -> bool: return lp != house)
	assert_eq(got, street, "the nearest open spot, not the house the nearest hex centre lies in")


func test_the_nearest_spot_is_kept_when_open_and_none_is_reported() -> void:
	var a := Vector3(1, 0, 20)
	var b := Vector3(30, 0, 2)
	assert_eq(Stations.pick_open([[9.0, b], [1.0, a]], func(_lp: Vector3) -> bool: return true), a)
	assert_eq(Stations.pick_open([[9.0, b], [1.0, a]], func(_lp: Vector3) -> bool: return false), Vector3.INF)
	assert_eq(Stations.pick_open([], func(_lp: Vector3) -> bool: return true), Vector3.INF)

extends GutTest
## Bellford's bank shares follow the Verdance departure gate (Bellford.gate_scale, data/bellford.json
## starter.gate_ref): the bridge and the short rocket keep their place in the arc if the gate moves.


func test_no_ref_means_no_scaling() -> void:
	assert_eq(Bellford.gate_scale({}), 1.0, "older profiles keep their shares")


func test_shares_follow_the_gate() -> void:
	var gate: float = Homeward.leave_pct(Homeward.planet_index("verdance"))
	assert_gt(gate, 0.0, "Verdance has a departure gate")
	assert_almost_eq(Bellford.gate_scale({"gate_ref": gate}), 1.0, 0.0001, "tuned at the gate: as tuned")
	assert_almost_eq(Bellford.gate_scale({"gate_ref": gate * 0.5}), 2.0, 0.0001, "a gate twice as far: banks twice as clean")


func test_data_names_its_gate() -> void:
	var st: Dictionary = BellfordRiver.cfg().get("starter", {})
	assert_almost_eq(float(st.get("gate_ref", 0.0)), Homeward.leave_pct(Homeward.planet_index("verdance")), 0.0001,
		"starter shares are tuned at today's gate (scale 1.0 now)")

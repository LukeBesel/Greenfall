extends GutTest

func nav_strip() -> Control:
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	nav.size = Vector2(280,106)
	nav.home = "20 m"
	nav.destination = "Garden Row  2 km"
	nav.home_m = 20.0
	nav.goal_m = 2000.0
	return nav

func test_precedence_on_resume() -> void:
	var nav = nav_strip()
	var old := GameState.flags
	GameState.flags = {}
	for angle in [-180,-90,0,90,180]:
		nav.home_angle = angle
		nav.route_angle = angle
		nav.personal_angle = angle
		for selected in [false,true,false,true,false]:
			Waypoint.set_personal(Vector3.UP*900 if selected else Vector3.ZERO)
			GameState.flags["events"] = {"active":{"id":"rare_part_signal"}}
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			nav.personal = "" if Waypoint.personal_point()==Vector3.ZERO else "9 km"
			for meters in [10,40]:
				nav.goal_m = meters
				var pins = nav.layout_pins(nav.get_theme_default_font())
				assert_eq(pins.size(),1)
				assert_eq(pins[0].kind,"pin" if selected else ("goal" if meters==10 else "home"))
	GameState.flags = old

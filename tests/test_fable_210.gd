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

func test_tie_hysteresis() -> void:
	var nav = nav_strip()
	var font = nav.get_theme_default_font()
	for hz in [30,60,120]:
		var changes := [0,0]
		var last := ["",""]
		for i in range(2*hz):
			nav.route_angle = wrapf(360.0*i/hz,-180.0,180.0)
			nav.home_angle = nav.route_angle
			nav.personal_angle = nav.route_angle
			nav.goal_m = 20.0 + (0.1 if i%2 else -0.1)
			nav.personal = "500 m" if i>=hz and i<hz+3 else ""
			var current: String = nav.layout_pins(font)[0].kind
			var stable: String = last[1] if last[1] in ["home","goal"] and nav.personal=="" and absf(nav.goal_m-nav.home_m)<0.5 else current
			if nav.personal!="": assert_eq(stable,"pin")
			for j in 2:
				var next: String = [current,stable][j]
				if i>0 and next!=last[j]: changes[j]+=1
				last[j] = next
		print("F210 ",hz," raw/stable ",changes)
		assert_eq(changes[1],2)
		assert_gt(changes[0],hz)

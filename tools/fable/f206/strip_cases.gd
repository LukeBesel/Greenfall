extends RefCounted
## F206. Seeded adversarial cases for the heading tape and the run of one case on the real control.
## A case: {width, depth, heading, pins: [{kind, angle, metres, name}], robots: [{angle, distance, role}]}
## Angles are degrees from the camera's forward, as the game stores them (negative = left).

const Probe := preload("res://tools/fable/f206/strip_probe.gd")
const Oracle := preload("res://systems/fable/f206/strip_oracle.gd")
const VIEWS: Array[float] = [853.0, 960.0, 1280.0, 1366.0, 1600.0, 1920.0, 2560.0]
const ROLES: Array[String] = ["clean", "haul", "water"]
const METRES: Array[float] = [26.0, 81.0, 99.0, 100.0, 640.0, 950.0, 1840.0, 5480.0]
const MAIN_SITES: Array[int] = [0, 9, 7, 8, 2, 4, 5]


## The strips the game really gives the tape at each window width, with the wallet and the goal
## card in their places (as tests/test_waypoint_trail.gd lays them out), with and without a flag.
static func strip(view_w: float, with_pin: bool) -> Vector2:
	var view := Vector2(view_w, view_w * 0.5625)
	var r: Rect2 = Waypoint.Badge.Navigator.slot(Rect2(Vector2.ZERO, view),
		[Rect2(18, 16, 160, 86), Rect2(view_w - 322, 16, 304, 136)], with_pin)
	return r.size


## The label the game would write: "<town>  <distance>" when the town's name fits the named
## badge (134 px at 16 px), else the distance alone. As Waypoint._track_nav and Badge.route_size.
static func label(font: Font, name: String, metres: float) -> String:
	var d: String = Waypoint.Badge.distance_text(metres)
	if name != "" and font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= 134:
		return name + "  " + d
	return d


static func make(p_seed: int, font: Font) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var with_pin := rng.randf() < 0.7
	var size := strip(VIEWS[rng.randi() % VIEWS.size()], with_pin)
	# Headings sit on north half the time, so every bearing below wraps through 0/360.
	var heading := rng.randf_range(-6.0, 6.0) if rng.randf() < 0.5 else rng.randf_range(-180.0, 180.0)
	var anchor := rng.randf_range(-80.0, 80.0)
	var pins: Array = []
	var kinds: Array[String] = ["goal", "home"]
	if with_pin:
		kinds.append("pin")
	for kind: String in kinds:
		if rng.randf() < 0.15:
			continue
		var a := anchor + rng.randf_range(-9.0, 9.0)
		var roll := rng.randf()
		if roll < 0.2:
			a = rng.randf_range(-180.0, 180.0)
		elif roll < 0.3:
			a = [75.0, -75.0, 74.9, -74.9, 180.0, -180.0, 179.9, -179.9][rng.randi() % 8]
		elif roll < 0.45:
			a = anchor  # exactly coincident
		var metres := METRES[rng.randi() % METRES.size()]
		var name := ""
		if kind == "goal" and rng.randf() < 0.7:
			name = HubPlan.hub_name("verdance", MAIN_SITES[rng.randi() % MAIN_SITES.size()])
		pins.append({"kind": kind, "angle": a, "metres": metres, "name": name,
			"label": label(font, name, metres) if kind == "goal" else Waypoint.Badge.distance_text(metres)})
	var robots: Array = []
	var clusters := rng.randi_range(0, 4)
	for c: int in clusters:
		var centre := anchor + rng.randf_range(-20.0, 20.0) if rng.randf() < 0.6 else rng.randf_range(-90.0, 90.0)
		for k: int in rng.randi_range(1, 7):
			robots.append({"angle": centre + rng.randf_range(-7.0, 7.0), "distance": rng.randf_range(0.02, 1.0),
				"role": ROLES[rng.randi() % ROLES.size()]})
	return {"seed": p_seed, "size": size, "heading": heading, "pins": pins, "robots": robots}


## Loads a case into a tape (the probe or any Navigator).
static func load_into(nav: Control, c: Dictionary, turn: float = 0.0) -> void:
	nav.size = c.size
	nav.heading = float(c.heading) + turn
	nav.destination = ""
	nav.home = ""
	nav.personal = ""
	for p: Dictionary in c.pins:
		match p.kind:
			"goal":
				nav.destination = p.label
				nav.route_angle = p.angle
			"home":
				nav.home = p.label
				nav.home_angle = p.angle
			"pin":
				nav.personal = p.label
				nav.personal_angle = p.angle
	nav.contacts.clear()
	nav.roles.clear()
	for r: Dictionary in c.robots:
		# As Navigator.scan stores them: compass bearing (heading + angle), distance share.
		nav.contacts.append(Vector2(nav.heading + float(r.angle), float(r.distance)))
		nav.roles.append(str(r.role))


## What the game drew for a loaded, drawn probe, judged by the oracle.
## {faults: [..], in_arc, shown_n, dropped_n, dropped_groups, cap_groups, kept_by_oracle (groups
## the game drops that the oracle keeps), sidestep_px, oracle_sidestep_px, worst_deg, crossings,
## oracle_crossings}
static func judge(nav: Control, c: Dictionary) -> Dictionary:
	var pins: Array = []
	for rec: Dictionary in nav.pins:
		var r := rec.duplicate()
		for p: Dictionary in c.pins:
			if p.kind == r.kind:
				r["metres"] = p.metres
		pins.append(r)
	var out := {"faults": Oracle.label_faults(pins, nav.size)}
	var d: Dictionary = nav.dots()
	var in_arc := 0
	for r: Dictionary in c.robots:
		if absf(wrapf(float(r.angle), -180.0, 180.0)) <= 75.0:
			in_arc += 1
	var shown_n := 0
	var side := 0.0
	var worst := 0.0
	var scale_x: float = (nav.size.x * 0.5 - 16.0) / 75.0
	for g: Dictionary in d.shown:
		shown_n += int(g.n)
		side += absf(float(g.shift))
		worst = maxf(worst, absf(float(g.shift)) / scale_x)
	var dropped_n := 0
	var cap := 0
	for g: Dictionary in d.dropped:
		dropped_n += int(g.n)
		if g.why == "cap":
			cap += 1
	out["in_arc"] = in_arc
	out["shown_n"] = shown_n
	out["dropped_n"] = dropped_n
	out["dropped_groups"] = d.dropped.size()
	out["cap_groups"] = cap
	out["conserved"] = shown_n + dropped_n == in_arc
	# The oracle on the same groups, nearest first, the same marks.
	var all: Array = nav.groups()
	var true_xs: Array = []
	for g: Dictionary in all:
		true_xs.append(nav.bearing_x(g.angle))
	var pin_xs: Array = []
	for p: Dictionary in nav.pins:
		pin_xs.append(float(p.x))
	var t0 := Time.get_ticks_usec()
	var best: Dictionary = Oracle.best_dots(true_xs, pin_xs, nav.size.x)
	out["oracle_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	out["kept_by_oracle"] = d.dropped.size() - best.dropped.size()
	var oside := 0.0
	for s: Dictionary in best.shown:
		oside += absf(float(s.x) - float(s.true_x))
	out["sidestep_px"] = side
	out["oracle_sidestep_px"] = oside
	out["worst_deg"] = worst
	out["crossings"] = Oracle.crossings(d.shown)
	out["oracle_crossings"] = Oracle.crossings(best.shown)
	out["groups"] = all.size()
	return out

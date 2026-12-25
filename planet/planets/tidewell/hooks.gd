extends RefCounted
## [tw-sea] Tidewell's hooks for the shared globe code (static functions, no class_name).
## Keep this file tiny: each hook's code lives in its own files beside it.


## What lies between the bases (outskirts_field.gd). Called once when the globe is ready.
## ctx: planet, grid, terrain, cells, hubs (Array[Vector3]), seed, keep_out (or null), focus.
static func outskirts(host: Node3D, ctx: Dictionary) -> Node3D:
	var node: Node3D = (load("res://planet/planets/tidewell/outskirts_field.gd") as GDScript).new()
	node.name = "TideOutskirts"
	host.add_child(node)
	node.call("setup", ctx)
	var reply: Node3D = (load("res://planet/planets/tidewell/harbour_answer.gd") as GDScript).new()
	reply.set("hubs", ctx.get("hubs", []))
	host.add_child(reply)
	var jobs: Node = (load("res://planet/planets/tidewell/island_jobs.gd") as GDScript).new()
	host.add_child(jobs)
	host.add_child((load("res://planet/planets/tidewell/sea_lines.gd") as GDScript).new())
	var mail: Node3D = (load("res://planet/planets/tidewell/mail_run.gd") as GDScript).new()
	mail.set("hubs", ctx.get("hubs", []))
	mail.set("field_out", node)
	host.add_child(mail)
	var grove: Node3D = (load("res://planet/planets/tidewell/grove_run.gd") as GDScript).new()
	grove.set("mail", mail)
	(mail.get("parts") as Dictionary)["grove"] = grove
	host.add_child(grove)
	var song: Node3D = (load("res://planet/planets/tidewell/song_run.gd") as GDScript).new()
	song.set("mail", mail)
	(mail.get("parts") as Dictionary)["song"] = song
	host.add_child(song)
	var lost: Node3D = (load("res://planet/planets/tidewell/lost_run.gd") as GDScript).new()
	lost.set("mail", mail)
	(mail.get("parts") as Dictionary)["ferry"] = lost
	host.add_child(lost)
	if DevHooks.has("autoplay") or DevHooks.has("tw-lost"):  # dev: a test player's hands on its screens
		host.add_child((load("res://tools/tw_lost_hands.gd") as GDScript).new())
	var wind: Node3D = (load("res://planet/planets/tidewell/wind_run.gd") as GDScript).new()
	wind.set("mail", mail)
	(mail.get("parts") as Dictionary)["wind"] = wind
	host.add_child(wind)
	var band: Node3D = (load("res://planet/planets/tidewell/tide_band.gd") as GDScript).new()
	band.set("field_out", node)
	band.set("mail", mail)
	host.add_child(band)
	var sea: Node3D = (load("res://planet/planets/tidewell/sea_life.gd") as GDScript).new()
	sea.set("grove", grove)
	sea.set("props", [jobs, mail, grove, song, lost, wind, band] as Array[Node])
	host.add_child(sea)
	host.add_child((load("res://planet/planets/tidewell/fun.gd") as GDScript).new())
	if DevHooks.has("tw-finish"):  # dev: plays the 100% film (tools/tw_finish_preview.gd)
		host.add_child((load("res://tools/tw_finish_preview.gd") as GDScript).new())
	if DevHooks.has("tw-answer"):  # dev: the end of the story (tools/tw_answer_preview.gd)
		host.add_child((load("res://tools/tw_answer_preview.gd") as GDScript).new())
	if DevHooks.has("tw-jobs"):  # dev: walks the islands' own jobs (tools/tw_jobs_preview.gd)
		host.add_child((load("res://tools/tw_jobs_preview.gd") as GDScript).new())
	if DevHooks.has("tw-mail"):  # dev: sails the last mail's round (tools/tw_mail_preview.gd)
		host.add_child((load("res://tools/tw_mail_preview.gd") as GDScript).new())
	if DevHooks.has("tw-grove"):  # dev: plays the walking forest (tools/tw_grove_preview.gd)
		host.add_child((load("res://tools/tw_grove_preview.gd") as GDScript).new())
	if DevHooks.has("tw-outer"):  # dev: plays the outer islands' jobs (tools/tw_outer_preview.gd)
		host.add_child((load("res://tools/tw_outer_preview.gd") as GDScript).new())
	if DevHooks.has("tw-travel"):  # dev: leaves in the middle of a chapter and returns (tools/tw_travel_preview.gd)
		host.add_child((load("res://tools/tw_travel_preview.gd") as GDScript).new())
	if DevHooks.has("tw-song"):  # dev: plays the song under the water (tools/tw_song_preview.gd)
		host.add_child((load("res://tools/tw_song_preview.gd") as GDScript).new())
	if DevHooks.has("tw-lost"):  # dev: plays the lost ferry (tools/tw_lost_preview.gd)
		host.add_child((load("res://tools/tw_lost_preview.gd") as GDScript).new())
	if DevHooks.has("tw-wind"):  # dev: plays the big wind (tools/tw_wind_preview.gd)
		host.add_child((load("res://tools/tw_wind_preview.gd") as GDScript).new())
	if DevHooks.has("tw-fauna"):  # dev: the animals at several bases (tools/tw_fauna_look.gd)
		host.add_child((load("res://tools/tw_fauna_look.gd") as GDScript).new())
	return node


## The finish moment at 100% clean (finish_film.gd): the tide comes in clean and the reef lights
## up. ctx: planet, index, lumi, site. Returns a node with `signal finished`, emitted once.
static func finish(world: Node, ctx: Dictionary) -> Node:
	return (load("res://planet/planets/tidewell/finish_film.gd") as GDScript).call("play", world, ctx)

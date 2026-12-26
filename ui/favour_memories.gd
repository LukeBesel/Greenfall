extends RefCounted
## The Codex keeps the place and the change together. These are display rows
## only, in FavourIndex order. Neither discoveries nor save data are extended.

# l10n:begin
const CHANGES := {
	"verdance:vf_piano": "The middle key springs back. There was a ticket for two underneath.",
	"verdance:vf_clock": "The old shift clock is running again.",
	"verdance:vf_bus": "The last bus is back on the board at 21:05, with a note in pencil.",
	"verdance:vf_kite": "The kite flies above the roof, with three names sewn on its tail.",
	"verdance:vf_tap": "The tap no longer drips, and the window box has had a drink.",
	"verdance:vf_nest": "The bird box has a new roof and a feather caught on it.",

	"ochre:ochre_favour_2": "All nine mugs are clean, even the one with the bent handle.",
	"ochre:ochre_favour_3": "Three sandbags on each foot keep the lunch shelter in place.",
	"ochre:ochre_favour_4": "Four drivers have matching pairs of dark lenses.",
	"ochre:ochre_favour_5": "Every nut on the spare wheel has had two turns.",
	"ochre:ochre_favour_6": "Three glass buttons will keep an old coat going another winter.",
	"ochre:ochre_favour_7": "The glass for the diner window is tied down on the truck.",

	"tidewell:bottles": "The wind plays the harbour call on five bottles again.",
	"tidewell:crab": "The little crab is home in the pool. It still waves.",
	"tidewell:seamark": "Six odd things make a tower the boats can see from the water.",
	"tidewell:sign": "The new sign is up, with all three pictures in boat paint.",
	"tidewell:pipe": "The leak is gone. The birds have a bath instead.",
	"tidewell:lantern": "A whale’s shadow fills the sail.",
	"tidewell:terns": "Three terns have taken their places on the posts.",
	"tidewell:phone": "The old phone rings again. A gull left a message.",

	"rime:brood": "Two ducklings have joined the big duck in the tub.",
	"rime:lamps": "All three ferry lamps shine across the lake.",
	"rime:beans": "Each stand has a pair of bean pots.",
	"rime:crates": "The flour crates are stacked clear of the leak.",
	"rime:supper": "Supper is packed. The second loaf is for the driver.",
	"rime:vanes": "All three weather vanes point the same way.",

	"anvil:4": "Nine paving stones are ready for the path.",
	"anvil:6": "The keeper’s three model barges are moored, shortest first.",
	"anvil:8": "The vine cutting has five leaves and a cane to climb.",
	"anvil:9": "The clock is set for the supper bell at six.",
	"anvil:11": "There are four litres of water for the kettle.",
	"anvil:14": "The damper is open and both flues are clear.",
}
# l10n:end


## Leave names and descriptions in the same form as other Codex tiles.
## The book translates both when showing them, also after changing language.
static func entries(finished: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for job: Dictionary in finished:
		var planet := str(job.get("planet", ""))
		var id := str(job.get("id", ""))
		var key := planet + ":" + id
		if not CHANGES.has(key) or not job.get("site") is int:
			continue
		var index := Homeward.planet_index(planet)
		if index < 0 or not Homeward.planet_open(index):
			continue
		var place := str(HubPlan.entry(planet, int(job["site"])).get("name", ""))
		if place == "":
			continue
		out.append({
			"key": "favour:" + key, "cat": "favours", "planet": planet,
			"id": id, "name": place, "desc": CHANGES[key]
		})
	return out

extends RefCounted
## [F221] What every earned paint, part, design and worker skin needs, as a graph built from the
## game's own data and rules (LumiStyle, Designs, Achievements, RobotDesign, RobotBuilder,
## Contracts). Read-only: no GameState is touched.
##
## Node ids
##   swatch:<id>  <slot>:<id>  advanced_picker      Lumi's Locker items (data/style_parts.json)
##   design:<id>                                    the six suits (data/designs.json)
##   theme:<id>  glow:<id>  livery:<id>  part:<id>  worker looks
##   ach:<id>                                       achievements an unlock reads
## Sources (things play produces)
##   stat:<k> flag:<k> list:<k> codex:<k> junk_kg:<k> research research_id:<k> hub_level
##   fleet_tier lumi_level cubes_earned currency:<id> locker achievements:<n> clears
##   builder_node (a RobotBuilder in the scene) starter_looks
##
## needs[node] is a list of alternatives; each alternative is a list of ids that must all hold.

const STYLE_SLOTS := ["pattern", "eye_shape", "head", "chest", "shoulders", "held", "companion"]

var needs: Dictionary = {}
var kind: Dictionary = {}  # node -> "item" | "design" | "ach" | "source"
var label: Dictionary = {}
## Parts the one Requests crate can hold: a single random draw, so not counted as a way to earn any one of them.
var crate_parts: Array[String] = []


func build() -> void:
	needs.clear()
	kind.clear()
	label.clear()
	crate_parts.clear()
	for s: Dictionary in LumiStyle.swatches():
		_style_item("swatch:%s" % s["id"], s.get("unlock", {}))
	for slot: String in STYLE_SLOTS:
		for o: Dictionary in LumiStyle.options(slot):
			_style_item("%s:%s" % [slot, o["id"]], o.get("unlock", {}))
	var adv: Dictionary = LumiStyle.data().get("advanced", {})
	_style_item(str(adv.get("id", "advanced_picker")), adv.get("unlock", {}))
	# LumiStyle.find_paint: the 3rd, 14th and 40th first clear near Lumi, with a Locker.
	for id: String in ["copper", "midnight", "rosegold"]:
		if needs.has("swatch:" + id):
			(needs["swatch:" + id] as Array).append(["clears", "locker"])
	_source("clears")
	for id: String in Designs.ids():
		var node := "design:" + id
		kind[node] = "design"
		var alts: Array = []
		if id != Designs.DEFAULT:
			for c: Dictionary in Designs.conds(id):
				alts.append([_cond(c)])
		else:
			alts.append([])
		needs[node] = alts
		# RobotDesign.theme_unlocked / glow_unlocked
		_item("theme:" + id, [[node, "locker"]])
	for glow: String in RobotDesign.GLOW_THEMES:
		_item("glow:" + glow, [["theme:" + str(RobotDesign.GLOW_THEMES[glow])]])
	# Liveries and three Builder parts are steps of the Requests reward track
	# (Contracts._grant_step); one step is a crate holding a random part Lumi lacks.
	var crate := false
	var by_track: Dictionary = {}
	for t: Dictionary in Contracts.track():
		match str(t.get("kind", "")):
			"livery":
				_item("livery:%s" % t["id"], [[_leaf("stat:contracts_done"), "locker"]])
			"builder":
				by_track[str(t["id"])] = true
			"builder_crate":
				crate = true
	for s: Dictionary in Contracts.shop():
		if not needs.has("livery:%s" % s["id"]):
			_item("livery:%s" % s["id"], [])  # on sale nowhere and on no track step
	# RobotBuilder parts, by their "source" (craft, craft_block_reason, buy_haggle).
	for p: Dictionary in RobotBuilder.all_parts():
		var pid := str(p["id"])
		var src: Dictionary = p.get("source", {})
		var alts: Array = []
		match str(src.get("kind", "")):
			"craft", "set":
				alts.append(_price(src))
			"research":
				alts.append(_price(src) + [_leaf("research_id:%s" % src.get("research", ""))])
			"haggle":
				alts.append(_price(src))
			"request":
				if by_track.has(pid):
					alts.append([_leaf("stat:contracts_done")])
		if pid in ["treads", "bobble_plant"]:
			alts.append(["starter_looks"])  # RobotBuilder._starter_looks
		if pid == "lucky_clover":
			alts.append([_leaf("builder_node")])  # RobotBuilder._salvage_find
		if crate and str(src.get("kind", "")) != "set":
			crate_parts.append(pid)
		for alt: Array in alts:
			alt.append("locker")  # RobotDesign.set_part: nothing is fitted without one
		_item("part:" + pid, alts)
	# RobotBuilder._starter_looks: the Builder node's own tick, a Locker and one robot built.
	kind["starter_looks"] = "source"
	needs["starter_looks"] = [["locker", "stat:robots_built", "builder_node"]]
	_source("builder_node")
	_source("stat:robots_built")
	_source("locker")


func _price(src: Dictionary) -> Array:
	var out: Array = []
	if float(src.get("parts", 0)) > 0.0 or str(src.get("part", "")) != "":
		out.append(_leaf("currency:parts"))
	if float(src.get("cubes", 0)) > 0.0:
		out.append(_leaf("currency:cubes"))
	return out


func _item(node: String, alts: Array) -> void:
	kind[node] = "item"
	needs[node] = alts


func _source(node: String) -> void:
	if not needs.has(node):
		kind[node] = "source"
		needs[node] = [[]]


## LumiStyle.unlock_met, branch by branch.
func _style_item(node: String, u: Dictionary) -> void:
	kind[node] = "item"
	if u.is_empty():
		needs[node] = [[]]
	elif u.has("design"):
		needs[node] = [["design:%s" % u["design"]]]
	elif u.has("cost"):
		var all: Array = ["locker"]  # LumiStyle.buy refuses without a Locker
		for cur: String in Currencies.fold(u["cost"]):
			all.append(_leaf("currency:" + cur))
		needs[node] = [all]
	elif u.has("lumi_level"):
		needs[node] = [["locker", _leaf("lumi_level")]]
	elif u.has("achievement"):
		needs[node] = [["locker", _ach(str(u["achievement"]))]]
	elif u.has("all"):
		var all: Array = ["locker"]
		for c: Dictionary in u["all"]:
			all.append(_cond(c))
		needs[node] = [all]
	elif u.has("cond"):
		needs[node] = [["locker", _cond(u["cond"])]]
	else:
		needs[node] = []  # unlock_met returns false: nothing can open it
	label[node] = str(u.get("text", ""))


func _leaf(node: String) -> String:
	_source(node)
	return node


func _ach(id: String) -> String:
	var node := "ach:" + id
	if not needs.has(node):
		kind[node] = "ach"
		var a: Dictionary = Achievements.def(id)
		needs[node] = [] if a.is_empty() else [[_cond(a.get("cond", {}))]]
	return node


## One Achievements.value_of / Designs._local_value condition as a source node.
func _cond(c: Dictionary) -> String:
	var type := str(c.get("type", ""))
	var key := str(c.get("key", ""))
	match type:
		"stat", "flag", "list", "codex", "junk_kg", "research_id", "currency":
			return _leaf("%s:%s" % [type, key])
		"achievements":
			var node := "achievements:%d" % int(c.get("target", 1))
			if not needs.has(node):
				kind[node] = "source"
				needs[node] = [[]]  # judged by count in Reach
			return node
		"research", "hub_level", "fleet_tier", "cubes_earned":
			return _leaf(type)
	return _leaf("unknown:%s:%s" % [type, key])


func items() -> Array[String]:
	var out: Array[String] = []
	for n: String in needs:
		if kind[n] == "item" or kind[n] == "design":
			out.append(n)
	out.sort()
	return out


## Everything that follows from `have` (ids taken as already true).
func closure(live_sources: Dictionary, have: Dictionary = {}) -> Dictionary:
	var got: Dictionary = have.duplicate()
	for n: String in needs:
		if kind[n] == "source" and live_sources.get(n, false) and (needs[n] as Array) == [[]]:
			got[n] = true
	var grew := true
	while grew:
		grew = false
		for n: String in needs:
			if got.has(n):
				continue
			if kind[n] == "source" and (needs[n] as Array) == [[]]:
				continue
			for alt: Array in needs[n]:
				var ok := true
				for req: String in alt:
					ok = ok and got.has(req)
				if ok:
					got[n] = true
					grew = true
					break
	return got


## Items that open only if they are already open: a loop through their own use.
## `uses`: {source: [item ids whose use is the only thing that writes it]}.
func self_cycles(live_sources: Dictionary, uses: Dictionary) -> Array[String]:
	var base := closure(live_sources)
	var out: Array[String] = []
	for n: String in items():
		if base.has(n):
			continue
		var given := {n: true}
		for src: String in uses:
			if n in (uses[src] as Array):
				given[src] = true
		var with_it := closure(live_sources, given)
		# Reached again through its own rule, not only because we said so?
		for alt: Array in needs[n]:
			var ok := not alt.is_empty()
			for req: String in alt:
				ok = ok and with_it.has(req)
			if ok:
				out.append(n)
				break
	return out


## The shortest list of missing sources per blocked item: why it cannot open.
func blockers(node: String, got: Dictionary, depth: int = 0) -> Array[String]:
	if got.has(node) or depth > 6:
		return []
	if kind.get(node, "source") == "source" and (needs.get(node, [[]]) as Array) == [[]]:
		return [node]
	var best: Array[String] = []
	var first := true
	for alt: Array in needs.get(node, []):
		var miss: Array[String] = []
		for req: String in alt:
			for b: String in blockers(req, got, depth + 1):
				if b not in miss:
					miss.append(b)
		if first or miss.size() < best.size():
			best = miss
			first = false
	if first:
		return [node + " (no rule)"]
	return best

extends RefCounted
## What only the profile file knows (the player's name, tools found, best shares, story beats, Heirlooms),
## copied into every world save under KEY. When profile.save and its backup are both lost,
## CradleMode.recover_index puts it back from the newest world. Saves from before this copy existed
## still prove part of it: how clean each planet is, and so its tools, and which planets were reached.

const KEY := "profile_echo"
const KEYS: Array[String] = ["name", "homeward", "heirlooms", "starseeds", "starseeds_total", "unlocked"]


static func stamp(d: Dictionary) -> void:
	if CradleMode.profile.is_empty() or SaveManager.slot != int(CradleMode.current_world().get("slot", -1)):
		return
	var e := {}
	for k: String in KEYS:
		if CradleMode.profile.has(k):
			e[k] = CradleMode.profile[k].duplicate(true) if CradleMode.profile[k] is Dictionary else CradleMode.profile[k]
	d[KEY] = e


## The newest readable copy among the world saves in `slots`, {} when none has one.
static func newest(slots: Array) -> Dictionary:
	var best := {}
	var at := -1.0
	for s: Variant in slots:
		var d := SaveManager.read_world(SaveManager.slot_path(int(s)))
		var e: Variant = d.get(KEY)
		var t := float(d["saved_unix"]) if SaveManager._number(d.get("saved_unix")) else 0.0
		if e is Dictionary and t > at and CradleMode.profile_well_formed(e):
			best = e
			at = t
	return best


## Fills profile dict `p` (IndexRecovery's, with its worlds; drive already set) and returns the line for
## the player.
static func restore(p: Dictionary) -> String:
	var ws: Array = p["worlds"]
	var echo := newest(ws.map(func(w: Dictionary) -> int: return int(w["slot"])))
	var drive := int((p.get("homeward", {}) as Dictionary).get("drive", 0))
	for k: String in KEYS:
		if echo.has(k):
			p[k] = echo[k].duplicate(true) if echo[k] is Dictionary else echo[k]
	var known: Variant = echo.get("homeward")
	var h: Dictionary = known.duplicate(true) if known is Dictionary else _proved(ws)
	h["drive"] = maxi(int(h.get("drive", 0)), drive)
	p["homeward"] = Homeward.sanitize(h)
	var techs: Array = p["homeward"]["techs"]
	var parts: Array[String] = []
	var nm := ProfileSlots.clean_name(echo["name"]) if echo.get("name") is String else ""
	if nm != "":
		parts.append(nm)
	for w: Dictionary in ws:
		var id := str(w.get("planet", "verdance"))
		var pct := float((p["homeward"]["pct"] as Dictionary).get(id, 0.0))
		if pct > 0.0 and (id == "verdance" or w == ws[int(p.get("current", 0))]):
			parts.append(TranslationServer.translate("%s %d%% clean") % [TranslationServer.translate(str(w["name"])), int(floorf(pct * 100.0 + 1e-6))])
	for t: Variant in techs:
		parts.append(Homeward.tech_name(str(t)))
	if parts.is_empty():
		return ""
	var line: String = TranslationServer.translate("Your profile file was lost. Restored from your planets: %s.") % ", ".join(parts)
	if echo.is_empty():
		line += " " + TranslationServer.translate("Your name was not in them. You can set it again under Profiles.")
	return line


## A planet's own save counts a little less than the best share its profile had (0.2491 for 0.2505 on
## the finished test save), so a tool this close to its mark was found.
const BEHIND := 0.01


## Older saves: each planet's own clean share, the tools that share finds, and the story of planets
## that were left behind for the next one.
static func _proved(ws: Array) -> Dictionary:
	var pct := {}
	var beats: Array = []
	var techs: Array = []
	var done := false
	var answered := false
	var last := 0
	for w: Dictionary in ws:
		last = maxi(last, maxi(Homeward.planet_index(str(w.get("planet", "verdance"))), 0))
	for i: int in range(ws.size() - 1, -1, -1):  # Verdance last: what counts there depends on the tools
		var w: Dictionary = ws[i]
		var id := str(w.get("planet", "verdance"))
		var k := Homeward.planet_index(id)
		var d := SaveManager.read_world(SaveManager.slot_path(int(w["slot"])))
		var share := float(RemoteProgress.snapshot_from_save(d, w).get("share", 0.0))
		var stats: Dictionary = d.get("stats", {})
		for t: Dictionary in Homeward.tech_defs():
			var at := float(t.get("at", 0.25))
			if str(t.get("planet", "")) == id and share < at and share >= at - BEHIND:
				share = at
		var needs: Array = Homeward.planet_def(k).get("needs_tech", [])
		if not needs.is_empty() and share >= 0.9999 and float(stats.get("planets_restored", 0.0)) >= 1.0:
			for pair: Variant in needs:  # it was recorded at 100%, which takes every tool
				if str(pair[0]) not in techs:
					techs.append(str(pair[0]))
		for pair: Variant in needs:
			if str(pair[0]) not in techs and not Homeward.tech_closed(str(pair[0])):
				share = minf(share, float(pair[1]))
		pct[id] = clampf(share, 0.0, 1.0)
		if Homeward.planet_open(k):
			Homeward._grant_tools(id, pct[id], techs)
		done = done or float(stats.get("homecoming", 0.0)) > 0.0
		answered = answered or bool((d.get("flags", {}) as Dictionary).get("cradle_answered", false))
		if k > 0 and float(stats.get("time_played", 0.0)) > 600.0:  # the welcome there was heard
			beats.append_array(["%s_arrive" % id, "%s_arc_arrive" % id])
		if k < last:
			beats.append(StoryArc.exit_beat(k))
	return {"pct": pct, "techs": techs, "beats": beats, "done": done, "launched": done, "answered": answered or done, "whole_cells": true}

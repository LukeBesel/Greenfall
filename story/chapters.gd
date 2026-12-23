class_name Chapters
extends RefCounted
## [chapters] The journey in chapters (data/chapters.json, keyed by planet id, or data/planets/<id>/chapters.json), so the player always
## knows which part of it they are in. A chapter starts at a story step (data/objectives.json id)
## or a goal (data/goals.json id) and lasts until the next one starts. A planet with its own
## data/planets/<id>/route.json uses the ids of that route instead, in its order, its hub steps
## (hub_fly_N, hub_wake_N, rocket_tier_N) included. The card's timeline is the
## story chain first, then the goal chain in file order: a step or goal belongs to the last chapter
## whose start comes at or before it, so a goal off the main path (one left over from earlier)
## belongs to the chapter the card is already in. A planet with no entry has no chapters (-1).
## Static: Objectives asks for the chapter of its step, ObjectiveCard shows its label.

static var _cfg: Dictionary = {}
static var _story: Dictionary = {}  # planet id -> its story steps' ids
static var _goals: Dictionary = {}  # planet id -> its goals' ids


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = PlanetFiles.chapters()
	return _cfg


## The planet's chapters in order ([] when it has none). "" = the planet the card is for.
static func list(planet: String = "") -> Array:
	var p: String = planet if planet != "" else PlanetSteps.planet()
	var v: Variant = cfg().get(p, [])
	return v if v is Array else []


## The planet's story steps' ids in card order (the default timeline): data/objectives.json, or the
## planet's own route with its hub steps filled in.
static func story_ids(planet: String = "") -> Array:
	var p: String = planet if planet != "" else PlanetSteps.planet()
	if not _story.has(p):
		_story[p] = _ids(PlanetSteps.objectives(Economy.read_json("res://data/objectives.json").get("objectives", []), p))
	return _story[p]


## The planet's goals' ids in file order (data/goals.json, or its own route's).
static func goal_ids(planet: String = "") -> Array:
	var p: String = planet if planet != "" else PlanetSteps.planet()
	if not _goals.has(p):
		_goals[p] = _ids(PlanetSteps.goals(Economy.read_json("res://data/goals.json").get("goals", []), p))
	return _goals[p]


static func _ids(steps: Array) -> Array:
	return steps.map(func(d: Dictionary) -> String: return str(d.get("id", "")))


## Where a chapter starts on the timeline: its story step's place in `steps`, else the number of
## steps plus its goal's place among the goals; -1 when its start is on neither list.
static func start_pos(ch: Dictionary, steps: Array = [], planet: String = "") -> int:
	var ids: Array = steps if not steps.is_empty() else story_ids(planet)
	var at: String = str(ch.get("starts_at", ""))
	var s: int = ids.find(at)
	if s >= 0:
		return s
	var g: int = goal_ids(planet).find(at)
	return ids.size() + g if g >= 0 else -1


## The chapter at a place on the timeline: the one with the latest start at or before `pos`.
static func at_pos(pos: int, steps: Array = [], planet: String = "") -> int:
	var l: Array = list(planet)
	var best: int = -1
	var best_at: int = -1
	for i: int in l.size():
		var sp: int = start_pos(l[i], steps, planet)
		if sp >= 0 and sp <= pos and sp >= best_at:
			best = i
			best_at = sp
	return best


## The chapter of story step `step` (its index in `steps`, the card's chain as ids; default
## the planet's story_ids).
static func of_step(step: int, steps: Array = [], planet: String = "") -> int:
	return at_pos(step, steps, planet)


## The chapter of a goal on the card after the story. "" = every goal done (the last chapter); a
## goal not on the planet's list counts as the last story step.
static func of_goal(goal_id: String, steps: Array = [], planet: String = "") -> int:
	var n: int = (steps if not steps.is_empty() else story_ids(planet)).size()
	var goals: Array = goal_ids(planet)
	var gi: int = goals.size() if goal_id == "" else goals.find(goal_id)
	return at_pos(n + gi if gi >= 0 else n - 1, steps, planet)


## The chapter whose id this is (-1: none).
static func index_of(id: String, planet: String = "") -> int:
	var l: Array = list(planet)
	for i: int in l.size():
		if str((l[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


## The furthest chapter among these ids (flags.chapters_seen), -1 when none is on this planet.
static func highest(ids: Array, planet: String = "") -> int:
	var best: int = -1
	for id: Variant in ids:
		best = maxi(best, index_of(str(id), planet))
	return best


static func entry(i: int, planet: String = "") -> Dictionary:
	var l: Array = list(planet)
	return l[i] if i >= 0 and i < l.size() else {}


## The chapter's number as the player reads it (1, 2, ...).
static func number(i: int) -> int:
	return i + 1


static func title(i: int, planet: String = "") -> String:
	var t: String = str(entry(i, planet).get("title", ""))
	return TranslationServer.translate(t) if t != "" else ""


## The card's small label: "Chapter 3 · The first crew" ("" without a chapter).
static func label(i: int, planet: String = "") -> String:
	var t: String = title(i, planet)
	if t == "":
		return ""
	return TranslationServer.translate("Chapter %d · %s") % [number(i), t]


## WREN's line as the chapter starts (English; the caller translates).
static func line(i: int, planet: String = "") -> String:
	return str(entry(i, planet).get("line", ""))


## What the chapter gave, said as it ends (translated; "" when none).
static func done_text(i: int, planet: String = "") -> String:
	var t: String = str(entry(i, planet).get("done", ""))
	return TranslationServer.translate(t) if t != "" else ""


## A notice with a chapter's done line after it, as one more sentence ("。" in Chinese and Japanese).
static func with_done(notice: String, done: String) -> String:
	if done == "":
		return notice
	var cjk: bool = Subtitles.max_chars_for(notice + done) == Subtitles.MAX_CHARS_CJK
	return notice + ("。" if cjk else ". ") + done

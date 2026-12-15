extends RefCounted
## Parts are found inside the junk, and only by Lumi's scoop and by the one robot kind whose job
## is finding them (Lucas, 15 Dec 2026: "Digging should not be part of the game"; "Parts are just
## found within the junk, but only you and the specific robot whose job it is to find them. Not
## other bots").
##
## One roll for each piece of junk taken. Nothing here pays, saves or reads the game: the caller
## passes the junk kind, the volume taken and its own RandomNumberGenerator, and gets whole Parts
## back. Rates were chosen on the pace model (tools/fable/parts_in_junk/model.py) so the Parts
## prices are met at today's pacing: Lumi 0.30 Parts for a standard 1.22-unit bite of mixed junk,
## the finder robot 0.10. docs/fable/PARTS_IN_JUNK.md has the tables.

enum Who { LUMI, FINDER, OTHER }

## A standard scoop bite (SphereField.FLAT_BITE_VOL).
const BITE: float = 1.22
## Parts for a bite of mixed junk. The numbers the pace model tuned.
const LUMI_PER_BITE: float = 0.30
const FINDER_PER_BITE: float = 0.10
## Lumi's Parts for one unit of each junk kind. Their mean over data/junk.json's mix is
## LUMI_PER_BITE / BITE (the test holds them to it). The split between kinds is a suggestion that
## keeps today's order (data/hub.json "materials": metal pays most, electronics drop the parts);
## only the mean is tuned.
const LUMI_PER_UNIT: Dictionary = {
	"electronics": 0.60, "metal": 0.40, "plastic": 0.20, "glass": 0.20, "rubber": 0.10, "paper": 0.10,
}


## Expected Parts for [param vol] units of one junk kind. Robots that are not finders get 0.
static func expected(who: Who, type_id: String, vol: float) -> float:
	if who == Who.OTHER or vol <= 0.0:
		return 0.0
	var per_unit: float = float(LUMI_PER_UNIT.get(type_id, LUMI_PER_BITE / BITE))
	if who == Who.FINDER:
		per_unit *= FINDER_PER_BITE / LUMI_PER_BITE
	return per_unit * vol


## Whole Parts found in one piece of junk: the whole part of the expectation, and one more with
## the chance of what is left. A large piece cannot pay less than a small one would on average.
static func roll(who: Who, type_id: String, vol: float, rng: RandomNumberGenerator) -> int:
	var e: float = expected(who, type_id, vol)
	if e <= 0.0:
		return 0
	var whole: int = int(floor(e))
	return whole + (1 if rng.randf() < e - float(whole) else 0)


## Mean Parts for a unit of mixed junk, given data/junk.json's "types" (id and weight).
static func mean_per_unit(who: Who, junk_types: Array) -> float:
	var total: float = 0.0
	var sum: float = 0.0
	for j: Dictionary in junk_types:
		var w: float = float(j.get("weight", 0.0))
		total += w
		sum += w * expected(who, str(j.get("id", "")), 1.0)
	return sum / total if total > 0.0 else 0.0

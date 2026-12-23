extends RefCounted
## Where the surprises along Sam's lamp roads stand and what is written on them (ochre_fun_roads.gd).
## Lamps are counted the way the story walks the road: 1 is the first one after the base it starts from.
##
## Each road has a running idea (a row: "sign", "tap", ..) that ends in a small payoff, and most have one
## bigger thing on the way. A thing stands a few metres past its lamp, across the road from it, so it is
## seen from the lamp before and never hides a lamp.

## [road's two bases, the base the walk starts from, the row, its lamps, {a bigger thing: its lamp}]
const ROADS: Array[Array] = [
	[Vector2i(0, 7), 0, "sign", [3, 6, 10, 13, 17, 20, 24, 27], {}],
	[Vector2i(7, 2), 7, "tap", [4, 8, 11, 18, 21, 25, 29], {"vending": 14}],
	[Vector2i(2, 6), 2, "hat", [4, 8, 12, 16, 25, 29, 32, 36], {"game": 21}],
	[Vector2i(6, 1), 6, "glove", [3, 7, 11, 15, 22, 26, 30], {"scales": 18}],
	[Vector2i(6, 3), 6, "count", [5, 10, 15, 20, 30, 35, 40, 44], {"door": 25}],
	[Vector2i(0, 5), 0, "strip", [4, 10, 16, 22, 28, 34, 41, 54, 62], {"horn": 48}],
	[Vector2i(4, 7), 7, "rain", [4, 10, 16, 28, 34, 40, 46, 52, 58], {"skittles": 22}],
	[Vector2i(5, 4), 4, "blank", [4, 9, 14, 19, 24, 29, 35], {}],
]

## kind -> [ground it takes (x, z), how far from the road's middle, turned towards the walker (degrees:
## 90 faces him square, 0 faces the road)]
const SIZE: Dictionary = {
	"sign": [Vector2(2.6, 1.0), 5.4, 62.0],
	"tap": [Vector2(1.8, 1.4), 5.0, 40.0],
	"vending": [Vector2(2.4, 2.0), 6.0, 34.0],
	"hat": [Vector2(3.4, 2.4), 5.8, 40.0],
	"game": [Vector2(3.4, 3.0), 6.4, 30.0],
	"glove": [Vector2(2.4, 1.4), 5.2, 62.0],
	"scales": [Vector2(6.4, 4.6), 7.6, 12.0],
	"count": [Vector2(1.6, 1.4), 4.9, 45.0],
	"door": [Vector2(3.0, 3.0), 6.6, 40.0],
	"strip": [Vector2(1.6, 0.8), 4.8, 60.0],
	"horn": [Vector2(2.4, 1.8), 5.6, 40.0],
	"rain": [Vector2(4.2, 2.4), 5.6, 45.0],
	"skittles": [Vector2(5.0, 8.4), 8.4, 0.0],
	"blank": [Vector2(2.6, 1.6), 5.4, 55.0],
}


## Sam, and the night shift underneath. He is right about the number every time: count them.
func sign_text(i: int) -> Array[String]:
	match i:
		0: return [tr("THE FLATS: 25 LAMPS\nS. OKAFOR"), tr("24. NIGHT SHIFT")]
		1: return [tr("22 FROM HERE\nCOUNT THEM"), tr("WE DID. 21")]
		2: return [tr("YOU COUNT\nIN THE DARK"), tr("THEY ARE LAMPS, SAM")]
		3: return [tr("15. I TOUCHED\nEVERY ONE"), tr("SO THAT WAS YOU. WET PAINT")]
		4: return [tr("SIGNS ARE FOR\nDIRECTIONS ONLY"), tr("STRAIGHT ON")]
		5: return [tr("8. BRING\nA WITNESS"), tr("7. HE SAYS 7 TOO")]
		6: return [tr("4. AND WHO HAS\nMY LADDER?"), tr("YOU GET IT BACK AT 3")]
	return [tr("1. LOOK AHEAD\nTHAT ONE"), tr("OH. WE LEFT OUT THE ONE\nWE WERE STANDING UNDER")]


func tap_text(i: int) -> String:
	match i:
		3: return tr("NEXT ONE WORKS\nHONEST")
		6: return tr("TOLD YOU")
	return tr("NEXT ONE WORKS")


func count_text(i: int) -> String:
	match i:
		0: return tr("B SHIFT\nALL HERE")
		1: return tr("COUNT AGAIN")
		2: return tr("BETTER")
		3: return tr("WHO MOVED?")
		4: return tr("NOBODY MOVED")
		5: return tr("IT IS VERY\nSMALL")
		6: return tr("FINE\nIT COUNTS")
	return tr("BENCH CUT\nEVERYONE IN")


## What the counters stood at.
const COUNTS: Array[int] = [14, 15, 14, 15, 15, 15, 15, 15]


func strip_text(i: int) -> String:
	match i:
		0: return tr("VERSE 1\nROLL STEADY")
		1: return tr("VERSE 2\nWITH FEELING")
		2: return tr("CHORUS\nEVERYONE")
		3: return tr("VERSE 3\nNOT YOU, SAM")
		4: return tr("VERSE 4\nWORDS LOST")
		5: return tr("WHISTLED")
		6: return tr("CHORUS\nTHE WHOLE TRUCK")
		7: return tr("BRIDGE\n(NO BRIDGE)")
	return tr("LAST LINE\nOH-7 HAS THE LAST NOTE")


## Sam's road song in half tones, a bar a note. Every line stops one note before home; the last one's
## last note is OH-7's. In verse 3 one bar is bent.
const SONG: Array[Array] = [
	[0, 4, 7, 4, 9, 7, 2],
	[0, 4, 7, 4, 9, 12, 7],
	[12, 12, 9, 7, 9, 4, 2],
	[0, 4, 6, 4, 9, 7, 2],
	[7, 4, 7, 9, 7, 4, 2],
	[12, 16, 19, 16, 21, 19, 14],
	[12, 12, 9, 7, 9, 12, 14],
	[5, 9, 12, 9, 5, 9, 7],
	[12, 12, 9, 7, 4, 2],
]


func rain_text(i: int) -> String:
	match i:
		0: return tr("DAY 1\nRAIN: 0\nREADY THOUGH")
		1: return tr("DAY 90\nRAIN: 0")
		2: return tr("DAY 140\nA CLOUD\nIT LEFT")
		3: return tr("DAY 200\nRAIN: 0\nCOOK LAUGHED")
		4: return tr("DAY 201\nCOOK BROUGHT\nHIS OWN")
		5: return tr("DAY 365\nRAIN: 0\nCAKE: 1")
		6: return tr("DAY 400\nIT RAINED!\n(ONE BOLT)")
		7: return tr("DAY 512\nI NO LONGER\nLOOK UP")
	return tr("DAY 513\nRAIN: 4 MM\nI WAS ASLEEP")


func vending_text(n: int) -> String:
	match n:
		0: return tr("COIN PLEASE\nTAKE YOUR TIME")
		1: return tr("THANK YOU")
		2: return tr("THE STRING\nAGAIN. FINE")
		3: return tr("SOLD OUT OF\nCOLD. HAVE WARM")
		4: return tr("THIS ONE IS\nFROM ME")
		5: return tr("LAST CAN\nI SAY THAT\nEVERY TIME")
	return tr("SEE YOU\nNEXT SHIFT")


func scales_text(n: int) -> String:
	match n:
		0: return tr("41 TONNES\nEMPTY THE TRUCK")
		1: return tr("0. STAND STILL")
		2: return tr("3 BAGS\nOF CEMENT")
		3: return tr("SAME AS SAM")
		4: return tr("TOO HEAVY\nLEAVE THE LANTERN")
	return tr("1 LUMP. NO ORE")


func skittle_text(n: int) -> String:
	if n < 0:
		return tr("SAM 9\nCOOK 9\nOH-7 10\n(DID NOT STOP)")
	if n >= 10:
		return tr("YOU 10\nTHE LAST ONE\nFELL LATE\nCOUNTS")
	return tr("SAM 9\nCOOK 9\nYOU %d") % n

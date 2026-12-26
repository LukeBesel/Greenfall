extends RefCounted
## The three stands, numbered from the left as seen from the pad. Every move is a complete
## checkpoint, including a duckling or crate in hand. No clock, inventory slot or live node.
## Rows return from JSON as floats. Read them as ints before doing arithmetic or comparing.

const FIRST := {
	"brood": [1, 0, 1],   # ducklings on each stand. The tub is in the middle.
	"lamps": [0, 1, 0],   # off, on, off
	"beans": [4, 2, 0],   # six potted beans
	"crates": [0, 0, 0],  # stand of each crate, smallest first. -1 is in hand.
	"supper": [0, 0, 0],  # portions packed from each stand
	"vanes": [1, 3, 2]    # quarter turns from the flag
}
const ORDER := [0, 2, 1, 0]  # bread, carrots, soup, bread


static func count(row: Array) -> int:
	return int(row[0]) + int(row[1]) + int(row[2])


static func crate_at(row: Array, stand: int) -> int:
	for size: int in 3:
		if int(row[size]) == stand:
			return size
	return -1


static func complete(key: String, row: Array) -> bool:
	match key:
		"brood": return int(row[1]) == 2
		"lamps": return count(row) == 3
		"beans": return int(row[0]) == 2 and int(row[1]) == 2 and int(row[2]) == 2
		"crates": return int(row[0]) == 2 and int(row[1]) == 2 and int(row[2]) == 2
		"supper": return count(row) == ORDER.size()
		"vanes": return count(row) == 0
	return false


## False leaves the player's work untouched. A wrong order costs nothing.
static func move(key: String, row: Array, k: int) -> bool:
	if k < 0 or k > 2 or row.size() != 3 or complete(key, row):
		return false
	match key:
		"brood":
			if k == 1 and count(row) == 1:
				row[1] = int(row[1]) + 1
			elif k != 1 and int(row[k]) == 1 and count(row) == 2:
				row[k] = 0
			else:
				return false
		"lamps":
			for j: int in 3:
				if absi(j - k) <= 1:
					row[j] = 1 - int(row[j])
		"beans":
			if int(row[k]) <= 0:
				return false
			var next: int = (k + 1) % 3
			row[k] = int(row[k]) - 1
			row[next] = int(row[next]) + 1
		"crates":
			var hand := crate_at(row, -1)
			var top := crate_at(row, k)
			if hand < 0 and top >= 0:
				row[top] = -1
			elif hand >= 0 and (top < 0 or hand < top):
				row[hand] = k
			else:
				return false
		"supper":
			var packed := count(row)
			if packed < 0 or packed >= ORDER.size() or k != int(ORDER[packed]):
				return false
			row[k] = int(row[k]) + 1
		"vanes":
			if int(row[k]) == 0:
				return false
			row[k] = (int(row[k]) + 1) % 4
		_:
			return false
	return true

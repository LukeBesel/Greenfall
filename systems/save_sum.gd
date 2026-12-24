extends RefCounted
## The checksum of a save file. Godot's compressed files have none: a few flipped bits on a disk were
## unpacked and parsed without a word, and more than half of the damaged files tried loaded as a
## slightly different game (other numbers, missing robots) that the next save then made permanent.
## Every save now ends with a last JSON key, KEY, holding the MD5 of all the bytes before it. Older
## builds ignore the key, and a file without one (every save from before) is read as it always was.

const KEY: String = "!sum"
const HEAD: String = ",\"!sum\":\""
const LEN: int = 9 + 32 + 2  # HEAD, 32 hex digits, "}


## `json` (one JSON object) with the checksum as its last key. A build that does not know the key and
## writes the dictionary back sorts it to the front, where it means nothing: that file then counts as
## one without a checksum, never as a damaged one.
static func seal(json: PackedByteArray) -> PackedByteArray:
	if json.size() < 3 or json[json.size() - 1] != 0x7D:  # {} has no key to put a comma after
		return json
	var sum := _md5(json, json.size() - 1)
	json.resize(json.size() - 1)
	json.append_array((HEAD + sum + "\"}").to_ascii_buffer())
	return json


static func _md5(bytes: PackedByteArray, n: int) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(bytes if n == bytes.size() else bytes.slice(0, n))
	return h.finish().hex_encode()


## True when the text carries a checksum that does not fit it. A checksum that is itself damaged (most
## of its frame is there) counts as wrong too.
static func broken(json: PackedByteArray) -> bool:
	if json.size() <= LEN:
		return false
	var at := json.size() - LEN
	var frame := json.slice(at, at + 9)
	frame.append_array(json.slice(-2))
	var want := (HEAD + "\"}").to_ascii_buffer()
	if frame != want:
		var same := 0
		for i: int in want.size():
			same += int(frame[i] == want[i])
		return same >= 8
	return json.slice(at + 9, at + 41) != _md5(json, at).to_ascii_buffer()

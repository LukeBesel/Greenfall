extends SceneTree
## O125: does a truncated ZSTD FileAccess read back whole when the same bytes were read just before? N=entries (default 20).
func _rd(p: String) -> String:
	var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return "<null>"
	var t := f.get_as_text()
	return "len=%d json=%s" % [t.length(), "ok" if JSON.parse_string(t) is Dictionary else "bad"]

func _initialize() -> void:
	var d := {}
	for i in int(OS.get_environment("N")) if OS.has_environment("N") else 20:
		d["k%d" % i] = "value %d %s" % [i, str(i * 7919)]
	var full := "user://full.save"
	var f := FileAccess.open_compressed(full, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_string(JSON.stringify(d))
	f = null
	var bytes := FileAccess.get_file_as_bytes(full)
	var half := "user://half.save"
	var h := FileAccess.open(half, FileAccess.WRITE)
	h.store_buffer(bytes.slice(0, bytes.size() / 2))
	h = null
	print("size full=%d half=%d" % [bytes.size(), bytes.size() / 2])
	print("half cold:        ", _rd(half))
	print("full:             ", _rd(full))
	print("half after full:  ", _rd(half))
	print("half again:       ", _rd(half))
	print("full:             ", _rd(full))
	print("half after full2: ", _rd(half))
	quit()

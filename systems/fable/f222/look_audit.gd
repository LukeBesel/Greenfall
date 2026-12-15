extends RefCounted
## [F222] Does every visible crew robot wear its own job's look, whoever else shares its name?
##
## The game keeps a look per robot TYPE (RobotDesign: theme, glow, livery, Builder parts) and
## dresses a body when it is made, rebuilt or the design changes. Units are told apart here by
## roster slot and body, never by display name: old saves and other planets can hold two workers
## with the same name. Read-only. One line per fault.

static func audit(crew: SphereCrew) -> Array[String]:
	var out: Array[String] = []
	var bodies: Dictionary = {}
	var slots: Dictionary = {}
	for u: Dictionary in crew.robots():
		var who := "slot %d %s (%s Mk %d)" % [int(u.get("slot", -1)), u["name"], u["type"], int(u["tier"]) + 1]
		if slots.has(int(u.get("slot", -1))):
			out.append("%s shares its roster slot with %s" % [who, slots[int(u["slot"])]])
		slots[int(u.get("slot", -1))] = who
		var b: Node = u.get("bot")
		if b == null:
			continue
		if not is_instance_valid(b):
			out.append("%s: its body was freed" % who)
			continue
		if bodies.has(b.get_instance_id()):
			out.append("%s shares a body with %s" % [who, bodies[b.get_instance_id()]])
		bodies[b.get_instance_id()] = who
		var type_id := str(u["type"])
		# Paint job.
		var worn: Array[String] = []
		for child: Node in b.get_children():
			if child.has_meta("livery") and not child.is_queued_for_deletion():
				worn.append(str(child.get_meta("livery", "")))
		if worn.size() > 1:
			out.append("%s wears %d paint jobs %s" % [who, worn.size(), worn])
		var have := worn[0] if not worn.is_empty() else ""
		if have != RobotDesign.livery_for(type_id):
			out.append("%s wears paint job '%s', its job's is '%s'" % [who, have, RobotDesign.livery_for(type_id)])
		var v := b.get("visual") as RobotVisual
		if v == null:
			continue
		if v.type_id != type_id:
			out.append("%s has the model of a %s" % [who, v.type_id])
		if v.theme_id != RobotDesign.theme_for(type_id):
			out.append("%s wears suit '%s', its job's is '%s'" % [who, v.theme_id, RobotDesign.theme_for(type_id)])
		var parts: Dictionary = RobotDesign.parts(type_id)
		var kit := RobotKit.of(v)
		var kit_live := kit != null and is_instance_valid(kit) and not kit.is_queued_for_deletion() and kit.get_parent() == v._body
		if RobotDesign.of(type_id).has("parts") != kit_live:
			out.append("%s %s Builder parts, its job %s" % [who, "carries" if kit_live else "carries no", "has none" if kit_live else "has %s" % [parts]])
		elif kit_live and kit._head_id != str(parts.get("head", "")):
			out.append("%s has head part '%s', its job's is '%s'" % [who, kit._head_id, parts.get("head", "")])
		var glow := RobotDesign.glow_color(str(RobotDesign.of(type_id).get("glow", "")))
		if glow.a > 0.0:
			for m: StandardMaterial3D in v._glow_mats:
				if not m.emission.is_equal_approx(glow):
					out.append("%s has lights %s, its job's are %s" % [who, m.emission.to_html(false), glow.to_html(false)])
					break
	return out

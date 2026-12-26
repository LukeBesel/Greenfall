class_name FinderTip
extends RefCounted
## Once in a game Juno mentions the Parts Finder: nothing else points to the one robot that looks for Parts
## (Lucas asked how a player gets them other than by hand). It waits for the first Haul Bug, whose Parts come
## first, and for the money, so what he names can be built then and there. Whoever finds it alone hears nothing.

const ID: String = "parts_finder"
const EVERY_S: float = 5.0


static func told() -> bool:
	return ID in (Banter.st()["seen"] as Array)


static func due(fleet: Fleet) -> bool:
	return fleet.count("haulbug") > 0 and fleet.count("finder") == 0 and fleet.can_build("finder")


## Asked every EVERY_S seconds until it is told.
static func look(fleet: Fleet, world: Node) -> void:
	if fleet.count("finder") > 0:
		Banter.mark_seen(ID)
		return
	var talk := world.get_node_or_null("Banter") as Banter
	if talk == null or not due(fleet):
		return
	if not (Settings.companion_chats and Settings.subtitles_enabled):
		if talk.hands_free():
			EventBus.toast.emit(TranslationServer.translate("The Bot Bay can build a Parts Finder. It looks for Parts in the trash while you clean."), "story")
			Banter.mark_seen(ID)
	elif talk._juno() != null and talk.aside({"id": ID, "beats": beats()}):
		Banter.mark_seen(ID)


static func beats() -> Array:
	return [
		{"juno": TranslationServer.translate("The Bot Bay can build a Parts Finder. It looks for Parts in the trash while you clean.")},
		{"lumi": TranslationServer.translate("And I've been picking them up one by one.")},
	]

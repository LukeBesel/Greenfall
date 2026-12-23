class_name VersionChoice
extends RefCounted
## The title's question about two versions of one profile (steam/cloud_versions.gd), in the same box as
## the title's other questions (ui/choice_box.gd). The version in place comes first, so Esc / B keeps it.


## Asks which version of profile n to play: the one in place or one of `archives`. True when another
## version is in place now. `first`: the question the title asks by itself, once.
static func ask(n: int, archives: Array[String], first: bool) -> bool:
	if archives.is_empty():
		return false
	var dir := SaveManager.profile_dir(n)
	var from := str(CloudVersions.about(archives[0]).get("from", ""))
	var options: Array[String] = [line(CloudVersions.describe(dir), _place("local" if from == "cloud" else "cloud") if first else TranslationServer.translate("Keep this version"))]
	for a: String in archives:
		options.append(line(CloudVersions.describe(a), _place(from) if first else TranslationServer.translate("Open the backup")))
	var text: String = TranslationServer.translate("This profile was played on two computers. Which version do you want to play? The other one stays as a backup under Profiles.") if first \
		else TranslationServer.translate("Nothing is lost: the version you don't play stays as a backup here.")
	var box := ChoiceBox.ask(TranslationServer.translate("Two versions of %s") % ProfileSlots.summary(n)["name"], text, options, false)
	var i: int = await box.chosen
	if i > 0 and not CloudVersions.open(dir, archives[i - 1]):
		ChoiceBox.ask("", TranslationServer.translate("The game could not be saved. Check for free disk space."), [TranslationServer.translate("Close")] as Array[String], false)
		return false
	if first and i == 0:
		CloudVersions.set_asked(archives[0])
	if i > 0 and n == SaveManager.profile_slot:
		CradleMode.reload_for_profile()
	return i > 0


static func _place(from: String) -> String:
	return TranslationServer.translate("This computer") if from == "local" else TranslationServer.translate("Steam Cloud")


## Two lines of a button: where it is from, then planet, share, play time and date.
static func line(d: Dictionary, head: String) -> String:
	var parts: Array[String] = [TranslationServer.translate(str(d["planet"]))]
	if float(d["pct"]) >= 0.0:
		parts.append(TranslationServer.translate("%s%% clean") % HUD.fmt_small_pct(float(d["pct"]) * 100.0))
	parts.append(ProfileSlots.hours(float(d["time_s"])))
	if float(d["saved_unix"]) > 0.0:
		parts.append(ProfileSlots.date_text(float(d["saved_unix"])))
	return head + "\n" + "  ·  ".join(parts)

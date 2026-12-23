extends RefCounted
## What Mr. Haddow of North Quay left on the islets (grove_run.gd). In the last mail the harbour
## office answers his complaint about the noise; here is what he did about it.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## find -> the words of its prompt, and its note.
static func of(find: String) -> Dictionary:
	match find:
		"chair":
			return {"do": _t("%s   set the deck chair up"), "title": _t("Pinned to the deck chair"),
				"body": _t("To whom it may concern,\n\nI have moved out here because of the noise. The gulls do not come this far. It is perfectly quiet.\n\nI shall stay for good.\n\nA. Haddow")}
		"sign":
			return {"do": _t("%s   stand the sign up"), "title": _t("On the back of the sign"),
				"body": _t("Notice.\n\nThe gulls have found me. I counted two on Monday and nineteen on Tuesday. I did not give them my lunch. They took it.\n\nI am moving to the next islet. This sign stays here to tell them off.\n\nA. Haddow")}
		"kettle":
			return {"do": _t("%s   light the stove"), "title": _t("Inside the kettle"),
				"body": _t("Day nine without neighbours.\n\nIt rained. The stove works. I said good morning to the kettle and caught myself waiting for an answer.\n\nIt is very quiet.\n\nA. Haddow")}
		"turtle":
			return {"do": _t("%s   cut the net away"), "title": _t("On the net post"),
				"body": _t("A turtle comes ashore here every spring. She makes no noise at all, and she is still the best company I have had this year.\n\nI mend my net so that it never catches her. If it has torn loose again, please cut it away. She knows the way from there.\n\nA. Haddow")}
		"hat":
			return {"do": _t("%s   pick up the hat"), "title": _t("Under the hat"),
				"body": _t("I give up.\n\nA gull has nested in my hat. Three eggs. For a week I have been walking on tiptoe so as not to wake them.\n\nI am going home to plant trees along the quay. Gulls need somewhere to sit. They will be noisy. I believe I have missed it.\n\nA. Haddow")}
	return {}


static func done(find: String) -> String:
	match find:
		"chair": return _t("The first mangroves are in. Their roots will hold this shore together.")
		"sign": return _t("Two islets planted. The sign says NO GULLS. A gull is sitting on it.")
		"kettle": return _t("Three islets planted. The kettle is singing again.")
		"turtle": return _t("Four islets planted. The turtle is back in the water.")
	return _t("All five islets are planted. The roots keep them clean from now on.")

extends RefCounted
## What the last mail says (mail_run.gd): the seven letters, in the order of the round, and the
## postcards from the sacks. The harbour's people wrote them the week they left.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func letters() -> Array[Dictionary]:
	return [
		{"title": _t("To Coral Reach"), "body": _t("Dear Ines,\n\nYou asked if the reef will miss us. I think it'll hardly notice. It was here before the first boat and it's in no hurry.\n\nLeave your diving mask on the hook. Someone will need it one day, and they'll wonder who kept it so clean.\n\nYour neighbour across the water,\nBram")},
		{"title": _t("To North Quay"), "body": _t("Dear Mr. Haddow,\n\nYour complaint about the noise has reached us. We have spoken to the seagulls. They have a complaint about you.\n\nWe suggest you share your lunch. It worked for the rest of us.\n\nThe harbour office")},
		{"title": _t("To the Old Ferry Dock"), "body": _t("Dear all,\n\nThe last ferry leaves on Friday. We counted the seats and we counted the people, then we took out the seats.\n\nNobody is left behind. That's the only rule on the timetable now.\n\nThe ferry crew")},
		{"title": _t("To the Ore Barge"), "body": _t("To the night shift,\n\nYou still owe the post office eleven stamps and one teapot. I've decided to forget the stamps.\n\nThank you for the light you left on for me every foggy night. You said it was for the loading. It never was.\n\nOlga, mail boat")},
		{"title": _t("To Pim's Hill"), "body": _t("Dear Pim,\n\nThe ferry is full, so Grandad's chair stays on the hill. I turned it to face the harbour. That way somebody's always watching for the boats.\n\nWhen you're big you can come back and sit in it. The view will have improved.\n\nLove,\nAunt Tilde")},
		{"title": _t("To whoever hears the big bell"), "body": _t("Hello,\n\nIf this bell is ringing again, somebody has stood it up. It weighs four tons, so you're stronger than I was, or you have a very good boat.\n\nWe steered by it for sixty years. In fog you can't see your own hands, but you can always hear home.\n\nOlga, mail boat")},
		{"title": _t("To the next captain"), "body": _t("Dear captain,\n\nThis one is for you. I left it in the home box because every round ends here.\n\nThe boat pulls a little to the left. She likes to be talked to. Half the letters say nothing much. Carry them anyway. People stand on the landing and wait for them.\n\nShe's yours now. Keep the bell polished.\n\nOlga")},
	]


static func postcards() -> PackedStringArray:
	return PackedStringArray([
		_t("\"The soup was better at your place. Don't tell Mum.\""),
		_t("\"Saw a whale. Bram says it was a rock. It waved.\""),
		_t("\"Your left boot is here. Your right boot is anyone's guess.\""),
		_t("\"We named the new gull after you. It is also very loud.\""),
		_t("\"Practice on Tuesday. Bring the other half of the tuba.\""),
		_t("\"Happy birthday! The cake is in the second sack. Was.\""),
		_t("\"The sea is flat, the sky is pink, and I can hear your bell from here.\""),
		_t("\"Wish you were here. There is room, everybody else is fishing.\""),
		_t("\"I won the regatta! I was the only boat. Still counts.\""),
		_t("\"The mangroves are up to my knee now. Come and see.\""),
		_t("\"Tell the lighthouse I said good night.\""),
		_t("\"If you find this, write back. I have all the time in the world.\""),
	])

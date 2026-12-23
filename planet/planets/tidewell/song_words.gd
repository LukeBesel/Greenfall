extends RefCounted
## The whale log of class two, North Quay school (song_run.gd): a page in each listening buoy, and
## the last one, which stays in the box on the quay.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func title() -> String:
	return _t("Whale log of class two")


static func pages() -> PackedStringArray:
	return PackedStringArray([
		_t("Monday.\n\nWe put our buoy in the water today. It has an ear at the bottom. Mats says buoys don't have ears. This one does, we built it.\n\nWhales seen: none.\nWhales heard: one! Or it was Mats.\n\nClass two, North Quay school"),
		_t("Thursday.\n\nWe heard it again. Miss Oda says it sings so that the others know where it is. When nobody answers, it sings louder.\n\nWe all answered. It is hard to sing like a whale. The baker came out to see if we were all right.\n\nWhales seen: none.\nWhales heard: one. It was not Mats."),
		_t("Friday.\n\nThe Corran men hung their old nets in the water because it was cheaper than taking them home. Miss Oda wrote them a letter. Then she wrote another one.\n\nWe think the whale should know which way is out, so we want to paint arrows on the bells. Miss Oda says whales can't read.\n\nWhales seen: a tail!!!\nWhales heard: one. It sounded sad."),
		_t("Last day of school.\n\nWe are going on the ferry tomorrow. The buoys stay here and keep listening. Somebody has to.\n\nThere is one line left on this page. If you see our whale, please fill it in.\n\nWhales seen:                    \n\nUnder it, in fresh ink: three. One of them is small."),
	])

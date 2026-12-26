extends RefCounted
## What the things on the beach say (wind_shore.gd). Olga, Pim, the night shift's teapot and the pair
## of boots are known from the last mail (mail_words.gd); Ruth kept the Pan Light.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## The words of a find's prompt.
static func do(kind: String) -> String:
	match kind:
		"crate": return _t("%s   set the crate upright")
		"boat": return _t("%s   pick up the toy boat")
		"boots": return _t("%s   pull the boots out")
		"cup": return _t("%s   look under the cup")
		"log": return _t("%s   unwrap the packet")
	return _t("%s   lift the lantern out")


## A page to read, {} where there is none.
static func page(kind: String) -> Dictionary:
	match kind:
		"crate":
			return {"kind": "receipt", "header": _t("F R E I G H T   N O T E"), "title": _t("One crate of tea"),
				"body": _t("To: the night shift, Ore Barge\nFrom: Olga, mail boat\n\nYou still have my teapot. You may as well have something to put in it.\n\nKeep dry.")}
		"boat":
			return {"kind": "letter", "header": _t("A   L E T T E R"), "title": _t("Rolled up in the bow"),
				"body": _t("Dear sea,\n\nthis is my boat. Her name is Ruth, like the lady at the light. Aunt Tilde says we cannot take everything with us, so she is going on ahead.\n\nPlease be careful with her. The sail is our second best towel.\n\nIf somebody finds her, put her back in the water. She is not finished yet.\n\nPim")}
		"log":
			return {"kind": "log", "header": _t("L O G   B O O K"), "title": _t("Pan Light, the last pages"),
				"body": _t("Monday. Forty-one lights across the water. I count them every evening. It is not in my orders.\n\nThursday. Nineteen. They are packing.\n\nFriday. Fog. The ferry did not get far. I talked to the small boats all night. By morning everybody had been counted twice.\n\nSaturday. One light. It is mine.\n\nFriday again. A very calm sea. Olga has come for me with the mail boat. She says nobody stays behind, and that this includes me.\n\nI have turned the lamp to face the harbour and left it lit. My own lantern goes on the last buoy, with this book. Whoever is home first can bring it in.\n\nRuth")}
	return {}


## Said once Lumi has seen to it, after its page where it has one.
static func done(kind: String) -> String:
	match kind:
		"crate": return _t("Three hundred years at sea, and the tea is still dry.")
		"boat": return _t("Pim's boat is on her way again.")
		"boots": return _t("Two boots, both of them left. The right ones are still anyone's guess.")
		"cup": return _t("Somebody was living in it. The cup stays. The tenant is going home.")
		"log": return _t("Ruth got home. One more thing is out there.")
	return _t("Scratched into its foot: RUTH, PAN LIGHT. PLEASE LEAVE IT ON.")


static func hung() -> String:
	return _t("Ruth's lantern is home, and it is lit. You can see it from the water.")

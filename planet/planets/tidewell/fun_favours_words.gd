extends RefCounted
## The radio supplies the translated island name. The note stays on its board.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func of(fav: String) -> Dictionary:
	match fav:
		"bottles":
			return {
				"title": _t("The harbour call"),
				"ask": _t("The rain has put five bottles out of tune at %s. Can you match them to the old horn?"),
				"body": _t("Crank the horn. Each bottle answers in turn. If it swings with the horn, leave it alone. Add water to lower a note. Tip a full bottle out to start again."),
				"thanks": _t("We heard all five notes from the quay. The wind can take it from here.")
			}
		"crab":
			return {
				"title": _t("A crab out for a walk"),
				"ask": _t("A little crab at %s won’t walk home alone."),
				"body": _t("Stand a few steps in front of the crab. It walks sideways while it can see you. Follow it to the pool. When it waves, step closer and wave back."),
				"thanks": _t("The crab is home. It still waves at everyone who goes past.")
			}
		"seamark":
			return {
				"title": _t("A landmark for the boats"),
				"ask": _t("Can you build a marker tall enough to see from the water at %s?"),
				"body": _t("Stack all six things on the round base. The weight on each hangs towards you. Walk around the pile to balance it. You can take the top one down."),
				"thanks": _t("The boats can see your tower from out at sea. Nobody guessed what it was made of.")
			}
		"sign":
			return {
				"title": _t("Room for three pictures"),
				"ask": _t("%s needs a new sign. We left you the boat paint."),
				"body": _t("Take a stencil from the rack, dip it in a pot and stamp the board. Fill all three spaces. Paint over anything you like. Put the stencil back and hang up the sign."),
				"thanks": _t("The sign is up. Now the boats slow down to look at it.")
			}
		"pipe":
			return {
				"title": _t("One last leak"),
				"ask": _t("There’s a leak at %s. We can’t find the shutoff valve."),
				"body": _t("Start at the spray. Follow the dripping pipes at each fork. The valve is under an old tub. Lift it and turn the wheel."),
				"thanks": _t("The leak has stopped. The birds have claimed the basin.")
			}
		"lantern":
			return {
				"title": _t("The shadow on the sail"),
				"ask": _t("Can you put the shadow show back together at %s?"),
				"body": _t("Turn the three tables. Watch the shadows on the sail until they make one picture. Pick the card that matches. The picture works backwards too."),
				"thanks": _t("We got a full house for the show. Three robots and a gull.")
			}
		"terns":
			return {
				"title": _t("Three empty perches"),
				"ask": _t("We’re counting terns at %s. They keep counting us instead."),
				"body": _t("Stand still inside each circle of stones. Count the studs on the post. One likes quiet. Turn your back to the one with two. Bring sardines to the one with three."),
				"thanks": _t("All three are in the book. One has a very good opinion of your head.")
			}
		"phone":
			return {
				"title": _t("Nobody’s on the line"),
				"ask": _t("An old phone is ringing at %s. We put it away in pieces."),
				"body": _t("Watch for a door that shakes when the phone rings. Open it. Find all three pieces, then answer the phone by the pennant."),
				"thanks": _t("The line is open again. We’re still waiting for somebody to call us back.")
			}
	return {}

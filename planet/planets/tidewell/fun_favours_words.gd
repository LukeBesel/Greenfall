extends RefCounted
## What the islands ask for (fun_favours.gd): WREN's lines when she passes a favour on and when it is
## done, and the note on the island's board. The askers are the robots and the things of the islands.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## {ask: [WREN's lines], title, body: the note on the board, thanks: [WREN's lines]}, translated.
static func of(id: String) -> Dictionary:
	match id:
		"bottles":
			return {
				"ask": [_t("Pim's Hill is on the radio. Somebody once hung five bottles up there, so that the wind could play the harbour call. Then it rained into them for years."),
					_t("It sounds like a dropped tray now. The robots would like the tune back, if you have a minute.")],
				"title": _t("From the lookout on Pim's Hill"),
				"body": _t("The five bottles by the orange pennant used to play the old harbour call when the wind blew. The rain has put too much in some. The sun has taken too much out of the others.\n\nMore water, lower note. Less water, higher note. A full bottle starts again empty.\n\nThe brass horn still knows how the call goes. Crank it, and it plays each note and lets the bottle answer. When they all agree, leave the rest to the wind."),
				"thanks": [_t("I can hear Pim's Hill from here. Five notes. In the harbour that meant supper is ready.")]}
		"crab":
			return {
				"ask": [_t("The robots on Kelp Shallows have lost one of their own. It spent a week among the crabs, and now it believes it is one."),
					_t("It only walks sideways, and only while it can see somebody. Could you see it home?")],
				"title": _t("From the crew on Kelp Shallows"),
				"body": _t("One of us has been away with the crabs. It walks sideways now.\n\nIt sits by the orange pennant. Stay in front of its face, not too near, and it comes along in its own way. When it can't see you, it sits down.\n\nWe have made it a pool by the other pennant. That seemed easier than arguing."),
				"thanks": [_t("Kelp Shallows says the crab has settled in. It waved at them with both claws. It has no claws. They waved back.")]}
		"seamark":
			return {
				"ask": [_t("The Ore Barge says nobody can see its sandbar at high tide. It would like a sea mark. Something tall."),
					_t("There are no stones out there. There is a washing machine.")],
				"title": _t("From the Ore Barge"),
				"body": _t("Wanted: one sea mark.\n\nStones: none. Other things: plenty. They lie round the old sleepers by the orange pennant.\n\nEach has an iron weight on its heavy end, and it lands with that end toward whoever puts it up. So walk round before you lift. If one side gets too heavy, the top comes down again.\n\nNobody will laugh. We are a barge. We sank."),
				"thanks": [_t("The Ore Barge can see its sea mark from every deck. It wants to know if the washing machine is still under warranty.")]}
		"sign":
			return {
				"ask": [_t("North Quay is on the radio. The robots there have cleaned the old quay sign. They cleaned it very well. It is blank now."),
					_t("Would you paint a new one? They have stencils. They say they have no taste.")],
				"title": _t("From the robots of North Quay"),
				"body": _t("The old sign had a picture on it. Then we washed it.\n\nBy the orange pennant there is a board, three stencils and four pots of boat paint. Any picture will do, in any place, in any colour. You can paint over it as often as you like.\n\nWe are going to love it. We took a vote on that this morning.\n\nHang it up when you are happy."),
				"thanks": [_t("North Quay has a sign again. The robots have been looking at it for an hour. That is a good review.")]}
		"pipe":
			return {
				"ask": [_t("Corran Rig has a leak. They know where the water comes out. They would like to know where it gets in."),
					_t("A pipe sweats while water runs in it. A dry pipe is only a pipe.")],
				"title": _t("From the crew on Corran Rig"),
				"body": _t("Water comes out of the ground by the orange pennant, and nobody here remembers turning it on.\n\nThere must be a valve at the other end. The men of the rig laid their pipes in a hurry and in the dark, so there are more pipes than reasons.\n\nFollow the wet one."),
				"thanks": [_t("Corran Rig is dry again. The birds complained, so the rig has kept them a bath.")]}
		"lantern":
			return {
				"ask": [_t("The robots at the Old Ferry Dock have found the lantern theatre from the last ferry. A lamp, a sail, and shadows."),
					_t("All they get is a heap. It must have been a picture once. They can't guess of what.")],
				"title": _t("From the ferry dock"),
				"body": _t("Found in the ferry's hold: one lamp, one sail, and scrap on three turntables.\n\nThe list says: children's evening, everybody guessed it at once. We have been looking for two weeks. We guessed scrap.\n\nTurn the three tables until the shadow is a picture. Then please tell us what it is."),
				"thanks": [_t("A whale. Now they all say they knew it. The Ferry Dock shows it every evening, and everybody guesses it at once.")]}
		"terns":
			return {
				"ask": [_t("The Tern Light keeps a book of its birds. Three lines are still empty, because those three don't care for company."),
					_t("Somebody would have to stand still. I know. But you could try.")],
				"title": _t("From the Tern Light"),
				"body": _t("Three posts, three terns, and no names in the book yet.\n\nThe first comes down when nothing moves.\nThe second is shy. It comes down behind your back.\nThe third is hungry. There are sardines in the box. Hold one and wait.\n\nStand inside the ring of white stones. One step, and they are off again."),
				"thanks": [_t("The Tern Light has all three in its book. The third line says: sat on a robot. Robot did not complain.")]}
		"phone":
			return {
				"ask": [_t("Far Rig has a complaint. A telephone is ringing there. It was ringing before anybody came."),
					_t("They can't find it. Could you go and listen?")],
				"title": _t("From the crew on Far Rig"),
				"body": _t("It rings. We have looked everywhere. We are good at looking and bad at ears.\n\nIt must be in the old machines round the orange pennant. Somebody took it apart and hid the pieces, so that it would be quiet at last. It was not.\n\nGo where it is loudest."),
				"thanks": [_t("So that was the call. A recorded voice with the time, and only eleven years slow. Far Rig has put the phone on a post, in case it is important.")]}
	return {}

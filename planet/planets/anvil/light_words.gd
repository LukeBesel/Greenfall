extends RefCounted
## Every text of the home light (home_light.gd, light_scene.gd). English here; tr() where it is shown.
## WREN speaks for all of them: nobody on the five planets is heard, only what she sees and a sound.

# l10n:begin
const PROMPTS: Dictionary = {
	"cover": "%s   pull the cover off",
	"crane": "%s   climb up to the crane",
	"furnace": "%s   tend the furnace",
	"ladle": "%s   take the ladle",
	"vents": "%s   cool the ring",
	"mould": "%s   open the mould",
	"switch": "%s   throw the switch",
}
const OPENED: String = "Somebody has greased these machines every spring, Lumi. I think I know who."
## What each planet does when its ring is on the mast.
const ANSWERS: Dictionary = {
	"copper": ["Bellford has lit every lamp on the bridge. It is noon there, Lumi.", "They say you should see it anyway."],
	"glass": ["That was OH-7's horn. Once to say thank you, and once because he likes the horn."],
	"bronze": ["Tidewell is ringing the harbour bell. They kept one back, just for this."],
	"cold": ["Rime has no bell and no horn. They have put a lamp in every window instead.", "It looks warm down there. I never thought I would say that."],
	"steel": ["The window in the head office has gone dark, and nobody is counting.", "It's all right. He has only gone outside to look."],
}
const FILM: Dictionary = {
	"rings": "One from each of them.",
	"white": "Five colours, and together they come out white.",
	"far": "I can see it from the Cradle, Lumi. I don't even need the good telescope.",
	"end": "Leave it on, please.",
}
const LIT: String = "The home light is lit."
# l10n:end

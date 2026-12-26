class_name KeyNames
extends RefCounted
## [prompts] What a keyboard key is called on the player's own keyboard, for prompts:
##  - the character the layout prints on the physical key (bindings are physical, so on AZERTY
##    the forward key reads "Z", on QWERTZ the Y key "Z"), on desktop display servers;
##  - short names as games print them ("Esc", "PgUp", "Num 1", "Caps Lock"), translated where
##    keyboards differ (German "Strg", "Leertaste");
##  - Mac names on macOS ("Return", "Delete", "Option", "Cmd", "Control").
## Arrow keys are drawn as arrows in badges (arrow_dir); in running text they are words.

## Names of actions outside Settings.REBINDABLE (Settings.display_name; never the raw id).
# l10n:begin
const ACTION_NAMES: Dictionary = {
	"ui_accept": "Confirm", "ui_cancel": "Back", "ui_tab_next": "Next tab", "ui_tab_prev": "Previous tab",
	"buy_max": "Buy as many as you can", "pin_goal": "Pin goal",
	"look_left": "Look left", "look_right": "Look right", "look_up": "Look up", "look_down": "Look down",
	"juno_tab_next": "Juno: next tab", "juno_tab_prev": "Juno: previous tab",
	"cmd_paint": "Mark ground", "cmd_erase": "Unmark ground", "cmd_send": "Send nearest robot", "cmd_next_role": "Next job",
	"cmd_fewer": "Fewer robots", "cmd_more": "More robots", "cmd_pin": "Set waypoint", "cmd_job": "Change this robot's job",
	"photo_take": "Take a photo", "photo_panel": "Hide or show the panel", "photo_hide": "Hide everything", "photo_free": "Free camera",
	"photo_reset": "Camera back to Lumi", "photo_closer": "Closer", "photo_farther": "Farther away", "photo_up": "Camera up", "photo_down": "Camera down",
	"photo_roll_left": "Tilt left", "photo_roll_right": "Tilt right", "photo_narrow": "Narrower view", "photo_wide": "Wider view", "photo_fast": "Move faster",
}
# l10n:end

## Display servers that can map a physical key to the layout's key.
const LAYOUT_SERVERS: Array[String] = ["Windows", "macOS", "X11", "Wayland"]


static func code_of(k: InputEventKey) -> Key:
	return k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode


## The key the current layout puts where this event's physical key is.
static func layout_key(k: InputEventKey) -> Key:
	if k.physical_keycode == KEY_NONE:
		return k.keycode
	var server := DisplayServer.get_name()
	if not server in LAYOUT_SERVERS:
		return k.physical_keycode
	var lk: Key = DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
	if server == "Windows":
		lk = windows_key(k.physical_keycode, lk, DisplayServer.keyboard_get_label_from_physical(k.physical_keycode))
	return lk if lk != KEY_NONE else k.physical_keycode


## On Windows the engine's answer (`by_code`) is wrong for three kinds of keys: the keypad reads as the
## arrow or editing key on the same spot (Num 8 was "Up"), a letter English does not have as the sign an
## American keyboard has there (Ö was "`"), and [ as {. `printed` is the character the key types. Only Latin
## letters: a Cyrillic or Arabic keyboard has the English ones on its keys too, and `by_code` finds those.
static func windows_key(physical: Key, by_code: Key, printed: Key) -> Key:
	if (physical & KEY_SPECIAL) != 0:
		return physical  # no layout moves these
	var latin: bool = printed > 127 and printed < 0x250
	var brace: bool = by_code in [KEY_BRACELEFT, KEY_BRACERIGHT] and printed > KEY_SPACE and printed <= 127
	return printed if latin or brace else by_code


## Short, player-facing name of a keyboard binding ("E", "Esc", "Space", "Num 4", "Return").
static func label(k: InputEventKey, mac: bool = OS.get_name() == "macOS") -> String:
	return name_of(layout_key(k), mac)


static func name_of(code: Key, mac: bool = false) -> String:
	var w: String = _word(code, mac)
	if w != "":
		return w
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return TranslationServer.translate("Num %s", "key") % str(code - KEY_KP_0)
	var kp: Dictionary = {KEY_KP_MULTIPLY: "*", KEY_KP_DIVIDE: "/", KEY_KP_SUBTRACT: "-", KEY_KP_ADD: "+", KEY_KP_PERIOD: "."}
	if kp.has(code):
		return TranslationServer.translate("Num %s", "key") % str(kp[code])
	if (code & KEY_SPECIAL) == 0 and code > KEY_SPACE:  # a printable key: its character
		return String.chr(code).to_upper()
	var s: String = OS.get_keycode_string(code)
	return s if s != "" else "—"


## Arrow keys point; every other key has no direction.
static func arrow_dir(k: InputEventKey) -> Vector2:
	match code_of(k):
		KEY_UP: return Vector2.UP
		KEY_DOWN: return Vector2.DOWN
		KEY_LEFT: return Vector2.LEFT
		KEY_RIGHT: return Vector2.RIGHT
	return Vector2.ZERO


static func _word(code: Key, mac: bool) -> String:
	if mac:
		match code:
			KEY_ENTER: return TranslationServer.translate("Return", "key")
			KEY_BACKSPACE: return TranslationServer.translate("Delete", "key")
			KEY_DELETE: return TranslationServer.translate("Fwd Del", "key")
			KEY_ALT: return TranslationServer.translate("Option", "key")
			KEY_META: return TranslationServer.translate("Cmd", "key")
			KEY_CTRL: return TranslationServer.translate("Control", "key")
	match code:
		KEY_ESCAPE: return TranslationServer.translate("Esc")
		KEY_SPACE: return TranslationServer.translate("Space")
		KEY_SHIFT: return TranslationServer.translate("Shift", "key")
		KEY_CTRL: return TranslationServer.translate("Ctrl", "key")
		KEY_ALT: return "Alt"
		KEY_TAB: return "Tab"
		KEY_ENTER: return TranslationServer.translate("Enter", "key")
		KEY_KP_ENTER: return TranslationServer.translate("Num Enter", "key")
		KEY_BACKSPACE: return TranslationServer.translate("Backspace", "key")
		KEY_DELETE: return TranslationServer.translate("Del", "key")
		KEY_INSERT: return TranslationServer.translate("Ins", "key")
		KEY_HOME: return TranslationServer.translate("Home", "key")
		KEY_END: return TranslationServer.translate("End", "key")
		KEY_PAGEUP: return TranslationServer.translate("PgUp", "key")
		KEY_PAGEDOWN: return TranslationServer.translate("PgDn", "key")
		KEY_CAPSLOCK: return TranslationServer.translate("Caps Lock", "key")
		KEY_META: return "Win" if OS.get_name() == "Windows" else "Super"
		KEY_UP: return TranslationServer.translate("Up", "key")
		KEY_DOWN: return TranslationServer.translate("Down", "key")
		KEY_LEFT: return TranslationServer.translate("Left", "key")
		KEY_RIGHT: return TranslationServer.translate("Right", "key")
		KEY_PRINT: return "PrtSc"
	return ""

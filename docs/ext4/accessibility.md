# Greenfall accessibility review

Reviewed the two draft heads separately. On Godot 4.7.2, 34 tests passed on #55 across input feel, subtitles, palette, and contrast. On #65, 25 tests passed across settings, save thumbnails, and UI sound, and the title-menu input walk passed 235 checks. The acceptance cases below exercise the combined settings paths.

| Area | PR #55 HUD and controls | PR #65 menus and settings |
| --- | --- | --- |
| Text and contrast | Separate 100–130% text scale, 80–150% UI scale, focus indicator, contrast tests, and three color-vision options. Some tools and markers still live in the world. | UI scale, brightness, a single color-blind palette toggle, and a short description for the focused setting. No separate text scale. |
| Subtitles | On by default, four sizes, no/soft/solid backing, speaker label, and different reading timing for CJK. | On by default, three sizes, and an optional solid background. |
| Input | Bindings and device glyphs, curved stick response, trigger hysteresis, Use buffering, and hold or toggle scoop. | Bindings, X/Y inversion, stick dead zone, sensitivity, hold or toggle scoop, and rumble on/off plus strength. |
| Motion and sound | Reduced motion, screen shake control, and separate effect, reward, and ambience volume settings. | Reduced motion, shake, a frame-rate limit, background mute, and separate mixer controls. |

[HUD branch](https://github.com/LukeBesel/Greenfall/pull/55/files) · [Menus branch](https://github.com/LukeBesel/Greenfall/pull/65/files)

## Fix before combining the settings

1. **Unify the saved fields.** #55 writes explicit `ui/colorblind_mode`, `ui/text_scale`, and `subtitles/backing`, plus Boolean aliases for older builds. #65 reads and writes the aliases and clamps subtitle size to 0–2. A profile saved with Extra Large (3), None backing, or a specific color mode can lose that preference on a round trip through a settings panel that only keeps the Boolean fields. #55 also maps legacy `background=false` to Soft, so a setting that previously showed no backing gains a band. Carry the explicit fields in the combined save and make an intentional migration choice for legacy false. [HUD settings loader](https://github.com/LukeBesel/Greenfall/blob/158880f707075e7f07ac86db31fbcd0b3ca9565d/autoload/Settings.gd#L395) · [Menus settings loader](https://github.com/LukeBesel/Greenfall/blob/3294665ad795b1d37b9f6c43bf6c01c66f4fdba5/autoload/Settings.gd#L362)
2. **Make the dead-zone slider reach gameplay.** #65 sets InputMap action dead zones. #55's move function calls `Input.get_vector(..., 0.0)` then applies a separate 0.16 radius. In a Godot 4.7.2 input probe, a 30% stick sample gave InputMap movement 0.222 at the 10% setting and 0 at the 50% setting. The #55 path gave 0.102 at both settings. Set the radial filter from the combined setting instead of stacking the two dead zones. Check move, look, remapped axes, and that a limited-travel stick can still reach full speed. [HUD movement](https://github.com/LukeBesel/Greenfall/blob/158880f707075e7f07ac86db31fbcd0b3ca9565d/planet/sphere/sphere_input.gd#L230) · [Menus slider target](https://github.com/LukeBesel/Greenfall/blob/3294665ad795b1d37b9f6c43bf6c01c66f4fdba5/autoload/Settings.gd#L968)
3. **Check the two text controls together.** #55 offers 130% text, 150% UI, and a 31 px Extra Large subtitle preset before scaling. At the combined settings limit that subtitle is about 60 canvas px before additional screen scaling. Verify that text still wraps in two readable lines at 1280 × 720, 1280 × 800, and a reduced effective viewport. Include Japanese and Simplified Chinese, the longest German labels, and controls used with a pad. Check focus and the Back action on the same pass. [Subtitle presets](https://github.com/LukeBesel/Greenfall/blob/158880f707075e7f07ac86db31fbcd0b3ca9565d/ui/subtitles.gd#L40)

## Missing coverage

| Priority | Gap | What would close it |
| --- | --- | --- |
| High | Screen narration and text alternatives | Add optional menu and HUD narration with predictable reading order. Provide equivalents for objective, value, direction, focus, settings labels, map milestones, and saves. Silent menu navigation and accessible labels should work from first launch. |
| High | Non-speech captions | Add an optional caption layer with a source and direction where needed, especially for the buried-part locator, machinery ready cues, and sound-only events. Ensure a visual alternative to any cue that gates progress. |
| High | Photosensitivity and motion | Audit the meteor flash, sky/lightning, [glitch] text, damage and interaction overlays, boost/landing FOV, camera auto-follow, and water shimmer. A reduced-motion preset should affect cinematics and world effects as well as the HUD. Check bright flashes separately against frequency and area thresholds. |
| High | World legibility | The HUD palette remaps 2D drawings. The globe has its own palette, while image and 3D viewport content use their own colors. Add shape or texture plus text/arrow cues for the active hex, clean progress, route marker, and restricted actions. Verify over pale ice, dusk water, and muddy brick as well as a neutral UI swatch. |
| High | Settings before the opening | Provide an accessible way to set captions, motion, and reading size before the first film and preserve choices on skip/replay. Verify with only a keyboard and only a controller. |
| Medium | Reading pace and repeat | Subtitle size and backing help, but users still need control over pacing. Check a longer hold or a replayable WREN/mission log, and ensure readable speaker names and overlapping-cue priority. |
| Medium | Motor control and one-handed play | Both expose action rebinding and scoop toggle. Verify every required action, including menu navigation, film skip, and map rotate, has a usable remap or equivalent. Add separate move/look dead zones where needed and a hold substitute for remaining sustained actions. |
| Medium | Independent spoken/caption controls | WREN currently uses on-screen text with an audio cue. Keep that cue independently controllable and caption the world sounds that matter. If recorded dialogue is added, give it a separate level and duck competing effects. Test zero audio with captions kept on. |

## Acceptance cases

| Case | Concrete pass condition |
| --- | --- |
| Legacy settings | Old on/off values load intelligibly. New Extra Large, Protanopia, and no backing survive title → pause → restart without a change of value. |
| Controls | A 30% deflection moves at a 10% dead zone and comes to rest at 50%, with separate checks for looking, held rebinds, and releasing the stick. |
| At launch | With controller only, turn on larger captions and reduced motion before the film, skip and replay once, then return to the title without losing those settings. |
| In a bright world | At noon on Rime and dusk on Tidewell, identify the target and the current hold/click action in grayscale with sound muted. Check key text against the 4.5:1 normal-text contrast reference on the rendered frame. |

Use the [Xbox Accessibility Guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/guidelines) and [Game Accessibility Guidelines checklist](https://gameaccessibilityguidelines.com/full-list/) as the review baseline. The [WCAG 2.2 flash threshold](https://www.w3.org/TR/WCAG22/#three-flashes-or-below-threshold) is a measurable reference for flash testing.

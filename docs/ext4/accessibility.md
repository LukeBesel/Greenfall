# Greenfall accessibility review

Reviewed the two draft heads separately. The settings and input code show what is exposed today. The checks below are for a build with both settings passes integrated.

| Area | PR #55 HUD and controls | PR #65 menus and settings |
| --- | --- | --- |
| Text and contrast | Separate 100–130% text scale, 80–150% UI scale, focus indicator, contrast tests, and three color-vision options. Some tools and markers still live in the world. | UI scale, brightness, a single color-blind palette toggle, and a short description for the focused setting. No separate text scale. |
| Subtitles | On by default, four sizes, no/soft/solid backing, speaker label, and different reading timing for CJK. | On by default, three sizes, and an optional solid background. |
| Input | Bindings and device glyphs, curved stick response, trigger hysteresis, Use buffering, and hold or toggle scoop. | Bindings, X/Y inversion, stick dead zone, sensitivity, hold or toggle scoop, and rumble on/off plus strength. |
| Motion and sound | Reduced motion, screen shake control, and separate effect, reward, and ambience volume settings. | Reduced motion, shake, a frame-rate limit, background mute, and separate mixer controls. |

[HUD branch](https://github.com/LukeBesel/Greenfall/pull/55/files) · [Menus branch](https://github.com/LukeBesel/Greenfall/pull/65/files)

## Fix before combining the settings

1. **Unify the saved fields.** #55 exposes `colorblind_mode` and `subtitle_backing` with Boolean compatibility properties. #65 presents Boolean rows and three subtitle sizes. Keep the full choices in one panel, load both older settings shapes, and check that a saved value never changes meaning after the second PR lands. Exercise all subtitle sizes and each color mode before and after a restart.
2. **Make the dead-zone slider affect actual stick movement.** #65 updates InputMap dead zones. #55 shapes the move vector in `InputFeel` with its own inner and outer values. Verify that changing the slider changes both the raw move path and look, with the same result after a restart. Check that drift suppression and a limited-travel stick still work.
3. **Confirm text at the settings limits.** #55 offers 130% text and 150% UI scale. Test both together at 1280 × 720 and 1280 × 800, including the longest German labels and Japanese/Chinese fallbacks. The game needs readable descriptions, a reachable Back action, full quest text, and focus that scrolls into view.

## Missing coverage

| Priority | Gap | What would close it |
| --- | --- | --- |
| High | Screen narration and text alternatives | Add optional menu and HUD narration with predictable reading order. Provide equivalents for objective, value, direction, focus, settings labels, map milestones, and saves. Silent menu navigation and accessible labels should work from first launch. |
| High | Non-speech captions | Add an optional caption layer with a source and direction where needed, especially for the buried-part locator, machinery ready cues, and sound-only events. Ensure a visual alternative to any cue that gates progress. |
| High | Photosensitivity and motion | Audit the meteor flash, sky/lightning, [glitch] text, damage and interaction overlays, boost/landing FOV, camera auto-follow, and water shimmer. A reduced-motion preset should affect cinematics and world effects as well as the HUD. Check bright flashes separately against frequency and area thresholds. |
| High | World legibility | A UI palette filter leaves the world to carry its own information. Add shape or texture plus text/arrow cues for the active hex, clean progress, route marker, and restricted actions. Verify over pale ice, dusk water, and muddy brick as well as a neutral UI swatch. |
| High | Settings before the opening | Provide an accessible way to set captions, motion, and reading size before the first film and preserve choices on skip/replay. Verify with only a keyboard and only a controller. |
| Medium | Reading pace and repeat | Subtitle size and backing help, but users still need control over pacing. Check a longer hold or a replayable WREN/mission log, and ensure readable speaker names and overlapping-cue priority. |
| Medium | Motor control and one-handed play | Both expose action rebinding and scoop toggle. Verify every required action, including menu navigation, film skip, and map rotate, has a usable remap or equivalent. Add separate move/look dead zones where needed and a hold substitute for remaining sustained actions. |
| Medium | Independent spoken/caption controls | Provide a channel for speech or radio voice and allow effects to duck under dialogue. Retain separate control of music, ambience, effects, interaction cues, and captions. Test zero audio with captions kept on. |

Use the [Xbox Accessibility Guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/guidelines) and [Game Accessibility Guidelines checklist](https://gameaccessibilityguidelines.com/full-list/) as the review baseline. The [WCAG 2.2 flash threshold](https://www.w3.org/TR/WCAG22/#three-flashes-or-below-threshold) is a measurable reference for flash testing.

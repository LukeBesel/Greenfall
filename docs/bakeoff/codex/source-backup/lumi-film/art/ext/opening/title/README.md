# title: the wordmark and the title card

| File | What |
|---|---|
| `greenfall_wordmark.png` | "GREENFALL", Inter Display Medium, all caps, tracking 0.30 em, cream `#e9e2d4` on transparent, 2400x416. No glow, gradient, bevel or shadow. The ink is centred; 4.5 % padding on each side. |
| `greenfall_wordmark_dark.png` | The same in graphite `#2b2d30`, for light backgrounds (store pages, documents). |
| `title_card.jpg` | The wordmark over `../orbit/key_limb.jpg`, 1920x1080: centred, ink 38 % of the screen width, caps centred 30 % from the top. |
| `title_card_sequence.mp4` / `.gif` | 5 s, 1280x720, 24 fps (GIF 480 wide, 12 fps): picture alone 0.5 s, wordmark eases in over 1.5 s, holds, eases out over 1.0 s from 3.75 s. The wordmark does not move; the picture pushes in 1.5 %. |

Rebuild: `python3 ../source/orbit/title_wordmark.py .` then
`python3 ../source/orbit/title_card.py ../orbit/key_limb.jpg greenfall_wordmark.png .`

For the game (storyboard section 7, step 4): `greenfall_wordmark.png` as a `TextureRect` on the film's canvas layer,
centred, 38 % of the screen width, alpha tweened by the `title_in` (1.5 s) and `title_out` (1.0 s) cues. Import it
with mipmaps on and no compression (lossless), filter linear. Inter is under the SIL Open Font License; the picture
contains only rendered glyphs.

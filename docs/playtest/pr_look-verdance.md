Requested by Lucas

Not ready yet: needs a review, and somebody has to look at pictures.

## What is new

Bellford's home town looks lived in where it is clean. When the last trash of a block is gone:

- **Curtains** hang behind the glass of about two in three upstairs windows, in worn linen, ochre, rose, blue and sage.
- **Flower boxes** of timber come out under some of the windows, one after another, at most 8 a block (4 on Low).
- **A chalk drawing** is on the pavement the next time Lumi comes that way: hopscotch, a sun, a house, a fish, a boat, a snail or a kite. Nobody sees it appear.

A dirty block has none of it. A new game starts with bare streets.

## What changed

- New: `planet/bellford/home_touches.gd` (what hangs where), `art/kit/home_kit.gd` (the shapes and drawings, all made in code), `tests/test_home_touches.gd`.
- **One line in a file that is not mine:** `planet/sites/site_manager.gd`, after the town's lawns. It is the only place that adds them.
- `planet/city_view.gd` and `planet/street_dressing.gd` are not changed. The windows are read from the facades that stand there (`inst_xf`).

Nothing is saved. It follows from the clean cells, so a loaded game shows at once what was earned. No new words, no outside files, no new material kinds.

## Cost

At most four more draw calls for the whole town, no shadows, nothing solid. Between two repairs nothing runs, except one look a second while a drawing still waits.

## Lit windows, one after another (not in this pull request)

The windows already light up at dusk, but all of them together. The change belongs in `art/shaders/building_city.gdshader`, which is not mine. It would cost no draw call and leave day and full night as they are. UNTESTED, only written down:

```glsl
// Each lit window has its own minute of the dusk.
float lamp_on(float pick) {
	float own = fract(pick * 61.7) * 0.86;
	return smoothstep(own, own + 0.14, life_night);
}
```

In the two places that make `lit` from `h21(id + 11.0 + ...)`, keep that number as `pick` and use `lamp_on(pick)` for `life_night`.

## How it was tested

Not run yet: the tests wait in the queue.

## UNTESTED

- UNTESTED: how it looks. Nobody has seen a picture yet.
- UNTESTED: the drawn game, its speed on Low, and a real save and Continue by hand. The test saves and loads the cells only.
- UNTESTED: the start town with its shop signs and landmark in place. The test builds its houses and street furniture, and tries a sign by hand.

To take pictures:

(command follows with the test results)

🤖 Generated with [Claude Code](https://claude.com/claude-code)

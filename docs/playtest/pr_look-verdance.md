Requested by Lucas

Reviewed by a second helper. The tests of the reviewed version have not run yet, so this is not READY.

## What is new

Bellford's home town looks lived in where it is clean. When the last trash of a block is gone:

- **Curtains** hang behind the glass of about two in three upstairs windows, in worn linen, ochre, rose, blue and sage.
- **Flower boxes** of timber come out under some of the windows, one after another, at most 8 a block (4 on Low).
- **A chalk drawing** is on the pavement the next time Lumi comes that way: hopscotch, a sun, a house, a fish, a boat, a snail or a kite. The blocks round the yard have one where there is room, farther out about every third. It comes while the place is behind the camera or more than 40 m away.

A dirty block has none of it. A new game starts with bare streets.

## What changed

- New: `planet/bellford/home_touches.gd` (what hangs where), `art/kit/home_kit.gd` (the shapes and drawings, all made in code), `tests/test_home_touches.gd`.
- **One line in a shared file:** `planet/sites/site_manager.gd`, after the town's lawns. It is the only place that adds them.
- `planet/city_*` and `planet/street_dressing.gd` are not changed. The windows are read from the facades that stand there (`inst_xf`).

Nothing is saved. It follows from the clean cells, so a loaded game shows at once what was earned. No new words, no outside files, no new material kinds.

## Cost

Five nodes and at most four more draw calls for the whole town, on Low too. No shadows, nothing solid. Between two repairs nothing runs, except one look a second while a drawing still waits.

## What the review changed

- The window models are read once, while the town loads. Before, all of them were read back from the graphics chip again in the frame a block was finished in.
- A drawing could appear in plain view from 16 m on. Now it waits until the place is behind the camera or 40 m away. A test covers this.

## For the lead to decide

- The street moment "tune" (`data/street_wakes.json`, from 31 clean blocks on) says "Nobody lives there. So who closed the curtain?" By then most clean houses have curtains. The two do not touch each other, but the line may want another look.
- There is already a hidden find called Hopscotch (`data/eggs.json`, its hint names Garden Row and Signal Heights). One of the drawings at home is a hopscotch too, without a find.

## Lit windows, one after another (not in this pull request)

The windows already light up at dusk, but all of them together. The change belongs in `art/shaders/building_city.gdshader`, which is not part of this job. It would cost no draw call and leave day and full night as they are. UNTESTED, only written down:

```glsl
// Each lit window has its own minute of the dusk.
float lamp_on(float pick) {
	float own = fract(pick * 61.7) * 0.86;
	return smoothstep(own, own + 0.14, life_night);
}
```

In the two places that make `lit` from `h21(id + 11.0 + ...)`, keep that number as `pick` and use `lamp_on(pick)` for `life_night`.

## How it was tested

First run, together with eleven other branches: `test_city_repairs` (13), `test_town_lawns` (8), `test_town_life` (29), `test_fun_street` (11) and `test_shader_preheat` (12) passed. `test_home_touches` (6 tests) had 21 failed checks in two of its tests. Both causes were in the test, and the game code is unchanged since:

- 20 checks said a flower box hangs 9 cm off the bare wall. The test looked only at corner points of the window model, and the apartments' sill is wider than the box, so none of its corners lie behind it. The sill stands 8 cm out there, and the box hangs 1 cm before it. The test now looks at the faces.
- 1 check put the trash back without setting the cells' state back, so the block stayed clean.

The whole home town came to 73 curtain pairs, 42 flower boxes and 14 drawings, 12304 triangles in all.

Second run, with the test put right: not run yet.

## UNTESTED

- UNTESTED: how it looks. Nobody has seen it drawn yet, by day or at dusk.
- UNTESTED: the speed of the drawn game on Low, and how long the frame takes in which a block is finished.
- UNTESTED: a real save and Continue by hand. The test saves and loads the cells only.
- UNTESTED: the start town with its shop signs and landmark in place. The test builds its houses and street furniture, and tries a sign by hand.

To look at it (the lines `[home-touches]` in the log say where the drawings and flower boxes are, in metres from the middle of the yard):

```
$GODOT --path . -- --fresh --orbit --no-intro --life-clean=9,1 --home-touches-report
```

With `--life-clean-at=20` added, the town is cleaned 20 seconds into play and the boxes come one after another. `--home-touches-off` shows the town without them.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

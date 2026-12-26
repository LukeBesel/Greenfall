Requested by Lucas

# Two more visions on Anvil's old TVs

Job B9, Anvil's part. Not READY: nobody has looked at the pictures yet, and the tests are asked for but have no result.

**What is new**
- **The first bridge** (Twin Flues), life that was not human: long before the two chimneys, two towers of iron earth stood in the same place. Small shelled builders pass grains of iron from one to the next, up both towers and out over the gap. We follow the last grain, which the smallest of them brought, to its place in the middle. Then the suns go down behind the bridge, every small door in the towers is lit from the bridge outward, and towers far over the plain answer.
- **Hands in the sand** (Cinder Gate): the evening before the last great pour. A child presses the last hand into the sand of the mould, everyone steps back, the ladle tips, and the iron runs over all the hands. The plate goes dark, but the hands glow on, because the iron is thickest there; the smallest one glows the longest. It fits what the base says already: "Anvil made the metal for every ship that left. Start where it was poured."
- Anvil now has five visions, listed oldest first: bridge, meadows, lanterns, hands, office. Old saves get the two new TVs the next time Lumi comes to those bases.
- No light flickers, the camera only glides, and with reduced motion it all but stands still. No new named characters. The robot who counts is not in either of them.

**Files**
- New: `story/visions/anvil_bridge.gd`, `story/visions/anvil_hands.gd`, `art/shaders/visions/anvil_bridge.gdshader`, `art/shaders/visions/anvil_hands.gdshader` (with their `.uid` files). All shapes and sounds are made in code; the only pictures used are textures the game has already.
- `data/planets/anvil/visions.json`: the two TVs, the two visions, new ages.
- `tests/test_visions_anvil.gd` (new): one TV each at the right base; both play to their end; both can be left early with E or Esc, and also while the static is up; no light flickers; the eye never jumps; the counts in the Codex and the Museum are right, also after saving and loading.
- `tests/test_visions.gd`: the total is now "at least 17", the same line as in Tidewell's branch.
- `docs/STORY_ARC.md`: two rows. `tools/words/new/playtest-visions-anvil.json`: the six new texts in six languages.

**How it was tested**
Tests asked for, no result yet: `test_visions_anvil`, `test_vision_sets`, `test_visions`, `test_vision_rewatch`.
Both camera paths were also drawn as rough sketches outside the game, with balls and boxes instead of the real shapes. They showed that the towers, the row of builders and the sun behind the gap, and the child, the ladle and the whole mould are in the picture at the right moments. They say nothing about how the visions look.

**How to look**
- `godot --path . -- --fresh --orbit --no-intro --planet-start=anvil --orbit-planet=anvil --vision-at=anvil_bridge --vision-use=8`, and the same with `anvil_hands`. `--vision-hold=16` keeps second 16.
- Or both at once as pictures: `godot --path . res://tools/vision_preview.tscn -- --scenes=anvil_bridge,anvil_hands --at=2,7,12,18 --out=PREFIX`.

**UNTESTED**
- How both look in the drawn game, in both renderers: colours, how bright the doors and the iron are, whether the hands read as hands, whether the people's hands meet the sand.
- How both sound.
- How long the first play hitches while the two new shaders are compiled.
- Whether the two TVs stand well at Cinder Gate and Twin Flues.
- The six languages have not been read by a native speaker.

needs a review

🤖 Generated with [Claude Code](https://claude.com/claude-code)

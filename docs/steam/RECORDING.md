# Recording the final trailer, clip and screenshots on a Mac

For the Claude who does it. The cloud version is a draft: no graphics card, low quality, 1280x720. The final needs a Mac with a graphics card, 1920x1080, 60 pictures a second, quality 3 (Ultra).

**Rules**
- **Nothing is uploaded or published.** Not to Steam, not to a video site, not as a public link. Lucas looks first and decides.
- **Seven game songs may not be used:** `greenfall_main`, `fall_of_lm1`, `clean_sweep`, `morning_shift`, `sunbaked`, `dune_caravan`, `strip_mine_shuffle` (all .mp3, see [the soundtrack notes](../../audio/songs/README.md)). The trailer has its own music file. The game's own sound is not recorded.
- Pictures, films and saves stay outside git. The repo is public.

**The short way:** steps 1 and 2 below, then

```bash
export GODOT="..."                  # the Godot program, its path is in AGENTS.md
export PF="$HOME/greenfall_files"   # your copy of the project files, see step 1
tools/trailer/record_mac.sh "$HOME/greenfall_film" check
tools/trailer/record_mac.sh "$HOME/greenfall_film" all
```

The script does everything below, one start of the game after the other. It also counts the pictures and checks their size. Give it single parts to go step by step: `verdance_start verdance_green planets gameplay stills_start stills_earned stills_green stills_planets mix edit clip`. `DRY=1` only prints the game commands. `ONLY=pile,bale` films single takes again; the earlier pictures move to `old/`.

## 1. What you need

- This branch, checked out and imported once: `"$GODOT" --headless --path . --import`. Godot 4.7.2.
- About **15 GB free**. The four film parts are about 6,000 pictures of 0.9 to 1.5 MB: 5 to 9 GB. The stills are under 50 MB.
- `ffmpeg` with `ffprobe`, and Python 3 with Pillow and numpy (`python3 -m venv`, then `pip install pillow numpy`; give the script `PY=/path/to/venv/bin/python`).
- A copy of these project files. In the cloud they are in `/mnt/project-files/`. A Mac has no `/mnt`, so keep the same folders inside `$PF`:

| File | For |
|---|---|
| `whole-game/ending_save.zip` | all five planets clean |
| `whole-game/landing_saves/1_ochre.zip` | a real played save, for the screenshots with screens |
| `trailer/audio/music.wav`, `trailer/audio/made/` | music and sounds |
| `trailer/store/library_logo_1280x720.png` | the logo at the end |

- The Mac on power, the screen on and unlocked. A Retina screen fits the window. On a plain 1920x1080 screen the window may come out smaller: the count after each run shows it.

## 2. Keep Lucas's own saves out of reach

Three locks, one behind the other:

1. **Another home folder.** On a Mac, Godot 4.7.2 builds its user folder from the `HOME` variable: `$HOME/Library/Application Support/Godot/app_userdata/Greenfall`. Start only the game with `HOME` set to a folder of our own. Then saves, `settings.cfg`, `renderer_override.cfg`, album, caches and logs all go there. `XDG_DATA_HOME`, which the cloud runner uses, does **nothing** on a Mac.
2. **Another save name.** `--save-dir=trailerfilm` makes the game use `saves_trailerfilm_round`. The real saves are in `saves_round`.
3. **No settings are written.** `--quality`, `--locale` and `--fresh` each switch that off. `--no-steam` keeps Steam and its cloud saves out.

Locks 2 and 3 alone protect the saves and `settings.cfg`, but caches and logs would still land in the real folder. And the real settings would change the picture. So always use lock 1.

**How sure:** very. Read in Godot's source for 4.7.2 (`platform/macos/os_macos.mm`, `get_config_path` and `get_data_path`) and in the game's code. `tools/check_export.sh` uses the same `HOME` method on a Mac. Not yet seen: a filming run with a window on a Mac. So the script asks Godot first, with an empty test project, where its user folder is, and stops if it is not ours. It also compares checksums of the real saves and settings before and after each run. Close the normal game while filming, or that check stops the script.

**Every run writes to the save. Unpack it again for every start.**

For the steps by hand, make this file once. Change the first three lines.

```bash
mkdir -p "$HOME/greenfall_film"
cat > "$HOME/greenfall_film/env.sh" <<'END'
export GODOT="/path/to/Godot.app/Contents/MacOS/Godot"
export PF="/path/to/the/project/files"
export REPO="/path/to/the/repo"
export OUT="$HOME/greenfall_film"
export FILM_HOME="$OUT/home"
export T="$REPO/tools/trailer/takes"
export CUT="$REPO/tools/trailer/edit.json"
USERDIR="$FILM_HOME/Library/Application Support/Godot/app_userdata/Greenfall"

# unpack ZIP: a fresh copy of a save, in our own home folder
unpack() {
  rm -rf "$OUT/unzip" "$USERDIR/saves_trailerfilm_round"
  mkdir -p "$OUT/unzip" "$USERDIR"
  unzip -q "$1" -d "$OUT/unzip" && mv "$OUT/unzip/saves_whole_round" "$USERDIR/saves_trailerfilm_round"
}

# film FOLDER flags: one start of the game
film() {
  folder="$OUT/film/$1"; shift
  mkdir -p "$folder"
  HOME="$FILM_HOME" "$GODOT" --path "$REPO" --resolution 1920x1080 --fixed-fps 60 --audio-driver Dummy \
    -s tools/trailer/director.gd -- --orbit --no-intro --no-steam --locale=en --quality=3 \
    --trailer-fps=60 --trailer-out="$folder" "$@" 2>&1 | tee -a "$folder/log.txt" | grep -aE '\[trailer\]|SCRIPT ERROR|Parse Error|Using Device'
}
END
```

**Driver:** no `--rendering-driver` flag. The project itself chooses Metal with Forward+ on a Mac. The start must say `Metal ... Forward+ ... Using Device`. If it says `OpenGL` or `Compatibility`, stop: that is the cloud's look.

**Sharpness:** on a Mac, quality 3 draws the 3D picture at 85% and sharpens it up with MetalFX (`systems/quality_upscale.gd`). From the code, `--rendering-driver vulkan` should draw it at 100%. If fine edges look soft, film one take both ways (`DRIVER=vulkan` in the script) and compare. Then use one of the two for everything.

## 3. Film

One block per run, in this order. **Keep the game window in view.** If another window covers it completely, macOS tells the game it is hidden and the filming stands still until you uncover it. `caffeinate -dims` in a second terminal keeps the screen on.

`--trailer-edit` keeps only the seconds that the cut shows. A take that the cut does not use then gives an empty folder: that is right. **Never use `--trailer-edit` for the clip.** The takes and their ids are in the files, which can still change; the ids below are from 23 December.

**1. `verdance_start.json`**, a new, dirty Verdance. Do not change the order: later takes use the ground and crews of earlier ones (`crew_low`, `crew_air` and `crew_flood` need `crew_march`).
```bash
. "$HOME/greenfall_film/env.sh"
film verdance_start --fresh --trailer="$T/verdance_start.json" --trailer-edit="$CUT"
```

**2. `verdance_green.json`**, the same places, clean. `launch` must stay last: the rocket leaves.
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film verdance_green --save-dir=trailerfilm --world=0 --trailer="$T/verdance_green.json" --trailer-edit="$CUT"
```

**3. `planets.json`**, four starts, one per planet.
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film planets --save-dir=trailerfilm --world=1 --trailer="$T/planets.json" --trailer-only=planet_ochre --trailer-edit="$CUT"
```
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film planets --save-dir=trailerfilm --world=2 --trailer="$T/planets.json" --trailer-only=planet_tidewell --trailer-edit="$CUT"
```
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film planets --save-dir=trailerfilm --world=3 --trailer="$T/planets.json" --trailer-only=planet_rime --trailer-edit="$CUT"
```
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film planets --save-dir=trailerfilm --world=4 --trailer="$T/planets.json" --trailer-only=planet_anvil --trailer-edit="$CUT"
```

**4. `gameplay.json`**, the clip with the game's own camera and HUD. Every picture is kept.
```bash
. "$HOME/greenfall_film/env.sh"
film gameplay --fresh --trailer="$T/gameplay.json"
```

**5. `stills_start.json`**, screenshots of the dirty Verdance, three of each to choose from.
```bash
. "$HOME/greenfall_film/env.sh"
film stills_start --fresh --trailer="$T/stills_start.json" --trailer-stills=3
```

**6. `stills_earned.json`**, screenshots with screens, from the played save, back on Verdance.
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/landing_saves/1_ochre.zip"
film stills_earned --save-dir=trailerfilm --world=0 --trailer="$T/stills_earned.json" --trailer-stills=1
```

**7. `stills_green.json`**, the clean Verdance, two of each.
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film stills_green --save-dir=trailerfilm --world=0 --trailer="$T/stills_green.json" --trailer-stills=2
```

**8. `stills_planets.json`**, one start per planet in the file. An Anvil take, if one is added, is `--world=4`.
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film stills_planets --save-dir=trailerfilm --world=1 --trailer="$T/stills_planets.json" --trailer-only=09_ochre --trailer-stills=1
```
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film stills_planets --save-dir=trailerfilm --world=2 --trailer="$T/stills_planets.json" --trailer-only=10_tidewell --trailer-stills=1
```
```bash
. "$HOME/greenfall_film/env.sh"
unpack "$PF/whole-game/ending_save.zip"
film stills_planets --save-dir=trailerfilm --world=3 --trailer="$T/stills_planets.json" --trailer-only=10_rime --trailer-stills=1
```

Each run ends with `[trailer] done`. The exit code says nothing: the tool ends itself hard. Before you film a take again by hand, move its old folder away, or old and new pictures mix.

The pictures are `film/PART/TAKE/00042.jpg`, where the number is the picture's place in the take. The three big store pictures of [KEY_ART_BRIEF.md](KEY_ART_BRIEF.md) are **not** in these files. `store_art.py` needs them and has no take yet.

## 4. Sound and cut

The sound list and the cut name files under `/mnt/project-files/`. The first two lines write copies with your folder instead.

```bash
. "$HOME/greenfall_film/env.sh"
mkdir -p "$OUT/work" "$OUT/final"
sed "s|/mnt/project-files/|$PF/|g" "$REPO/tools/trailer/sound_events.json" > "$OUT/work/sound_events.json"
sed "s|/mnt/project-files/|$PF/|g" "$CUT" > "$OUT/work/edit.json"
python3 "$REPO/tools/trailer/mix_audio.py" --music "$PF/trailer/audio/music.wav" --events "$OUT/work/sound_events.json" \
  --seconds 72 --out "$OUT/work/trailer_mix.wav"
python3 "$REPO/tools/trailer/edit.py" --takes "$OUT/film/verdance_start" "$OUT/film/verdance_green" "$OUT/film/planets" "$OUT/film/stills_earned" \
  --edit "$OUT/work/edit.json" --audio "$OUT/work/trailer_mix.wav" --size 1920x1080 --fps 60 --takes-fps 60 --crf 17 \
  --out "$OUT/final/greenfall_trailer_1080p60.mp4" --sheet "$OUT/final/greenfall_trailer_1080p60_sheet.jpg"
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,bit_rate,sample_rate -of default=nw=1 "$OUT/final/greenfall_trailer_1080p60.mp4"
```

It must print `missing takes: none`. A missing take becomes a grey card.

Steam asks for 5,000 kbps or more. `--crf 17` sets the quality, not the bitrate. Two draft takes, scaled up to 1920x1080 at 30 a second, came to about 30,000 kbps with it, so expect far more than 5,000 and a file of a few hundred MB. The script stops if the result is under 5,000; then lower the number.

The clip: `tools/trailer/record_mac.sh "$OUT" clip`. It joins the takes of `gameplay.json` uncut into `final/greenfall_clip_1080p60.mp4`. It is silent. `CLIP_AUDIO=file.wav` adds sound, for example a part of our own `music.wav`.

After a change to `sound_events.json`, run `mix` again before `edit`: the script keeps the last mix. `RANGE=20:28` makes a quick preview of those seconds in `work/`.

## 5. Look before you call it good

Play the whole film once with sound and once without. Then:

- [ ] The log says Metal and Forward+, has `[trailer] done`, and has no `SCRIPT ERROR`.
- [ ] Every picture is 1920x1080. Every take has all its pictures.
- [ ] No HUD, marker, beam, subtitle or toast in the trailer, except in `command`. The HUD is there in the clip.
- [ ] Nothing pops in, flickers or changes shape at the start of a take. No black or grey pictures.
- [ ] Lumi is in the picture, on the ground, not inside a pile or wall, and his face is lit in `open_face`, `last_can` and `05_friends`.
- [ ] `street_dirty` and `street_clean` match, and so do `park_dirty` and `park_clean`. Also `01_promise` and `02_change`.
- [ ] The five planets are the right ones for their names, and each looks clean and finished.
- [ ] The cuts sit on the beat. The can clinks when it lands. No sound is cut off.
- [ ] Text and logo are sharp, readable on a phone, and not over a face.
- [ ] All text in the game is English. No real brand, no debug text.
- [ ] Trailer: H.264, 1920x1080, 60 a second, over 5,000 kbps, AAC at 48,000 Hz, 72 seconds.
- [ ] None of the seven songs. Nothing uploaded. Lucas's own saves unchanged.

## 6. The take file

`{"about": "...", "warm": 4.0, "takes": [ ... ]}`. `warm` is how many seconds the game runs before the first take (4 if left out).

Places are in metres from the pad of a base: x to the right, z towards the viewer, h above the ground. Bearings are degrees: 0 looks away from the viewer, 90 to the right, 180 at the viewer. Seconds count from the start of the take.

**The world keeps what a take did to it:** cleaned ground, base level, upgrades and crews stay for all later takes. So does the hour, if the next take sets none.

**A take**

| Key | Value | If left out |
|---|---|---|
| `id` | name, and the folder for the pictures | needed |
| `secs` | length | needed |
| `site` | number of the base | 0, the first |
| `settle` | seconds the game plays first, not filmed | 3 |
| `hour` | time of day, 0 to 1; time and weather then stand still | not touched |
| `clouds` | 0 to 1, only together with `hour` | 0.35 |
| `hud` | `true` shows HUD, markers and screens | `false` |
| `events` | `true` lets showers and supply crates happen; once off, they stay off | `false` |
| `level` | level of the base | not touched |
| `upgrades` | `{"scoop_width": 6, ...}` | not touched |
| `clean` | `[[x, z, radius], ...]` ground as after a clean-up | none |
| `clean_line` | `[[x0, z0, x1, z1, half width], ...]` | none |
| `drop` | `[[x, z, model id, volume], ...]` one piece of junk each | none |
| `pile` | `[x, z, within]` makes `"mark"` the biggest pile near there | landmark |
| `no_crew` | `true` sends all robots away first | `false` |
| `crew` | list, see below | none added |
| `lumi` | see below | stands at `[0, 6]` |
| `cam` | list of camera keys, see below | the game's own camera |
| `ease` | `smooth`, `in`, `zoom` (even when pulling far away); any other word is a steady move | `smooth` |
| `zoom` | strength for `ease: zoom` | 20 |
| `command` | Robot Command view, that many metres up; leave out `cam` | off |
| `screen` | a page of Juno's screen: `map`, `robots`, `goals`, `music`, `codex`, `upgrades`; needs `hud` | closed |
| `fly_to` | number of a base: the rocket takes off for it when the take starts | stays |
| `hide` | `["part of a node path", ...]` hides more | nothing |
| `list` | `true` prints what hangs over the pad, to find such a name | off |

**`lumi`**

| Key | Value | If left out |
|---|---|---|
| `at` | `[x, z]`, or `["mark", right, 0, back]` | `[0, 6]` |
| `face` | bearing | 0 |
| `to` | a spot to face; wins over `face` | |
| `path` | `[[x, z], ...]` walked in order | stands |
| `walk` | 0 to 1: straight on at that speed; wins over `path` | |
| `speed` | 0 to 1, for `path` | 1 |
| `go`, `stop` | seconds when the walk starts and ends | 0, never |
| `scoop` | `[[from, to], ...]` seconds with the scoop on | off |
| `use`, `hop`, `press` | `[second, ...]` presses E, jumps, presses a cube | none |
| `boost` | `true` | off |
| `fill` | 0 to 1: how full his chest is | not touched |
| `sled` | level of the hover sled; he rides it | on foot |
| `happy` | how happy he looks, 0 to 1 | not touched |
| `hide` | `true`: not in the picture | seen |
| `stay` | `true`: not put back on his spot after `settle` | put back, unless he has a `path` |

**`crew`**, each entry: `type` (`scoopie`, `haulbug`, ...), `at` `[x, z]`, `n` (1), `tier` (2), `spread` in metres (6), `face` (0), `role` (none), `go` `[x, z, spread]` sends them there. They are real robots and then look for work.

**`cam`**, each key: `t` second (0), `pos` and `look` spots, `fov` (50), `roll` degrees (0). One key is a still camera.

**A spot** (`pos`, `look`, `to`)

| Form | Meaning |
|---|---|
| `[x, h, z]` | from the pad |
| `["lumi", right, up, back]` | from Lumi, along his first heading; a minus for `back` is in front of him. It moves with him |
| `["mark", right, up, back]` | from the base's landmark, or from the `pile`; `back` is towards the pad |

**Flags of `director.gd`**, after `--`: `--trailer=FILE`, `--trailer-out=FOLDER` (full paths), `--trailer-fps=60` (the same as `--fixed-fps`), `--trailer-only=a,b`, `--trailer-stills=N` (N pictures a take; `--trailer-edit` then does nothing), `--trailer-edit=FILE`.

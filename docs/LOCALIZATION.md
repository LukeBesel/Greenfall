# Localization

Greenfall uses Godot's built-in `TranslationServer` with gettext PO files. English is the source
language: every msgid is the English text, so an untranslated string simply shows in English.

```
locale/
  greenfall.pot   template, generated (never edit)
  pseudo.po       pseudo-locale, generated (never edit)
  de.po fr.po es.po pt_BR.po zh_CN.po ja.po
                  player-facing languages, with draft status in each PO header
```

Settings offers a language picker under Basics and Gameplay. `Settings.LANGUAGES` supplies
the choices to `ui/settings_panel.gd`. Use `python3 tools/l10n_status.py`
after extraction for the current counts. Coverage measures whether text is present. Native
review, tone and layout still need separate checks.

`project.godot` sets the fallback to English. At startup `autoload/FirstPicture.gd` requests
the likely language file. `Settings.apply_language()` calls `_load_translation()` for the
selected locale, registering its PO with `TranslationServer` when needed. Headless runs load
all available files in the language list so tests can switch freely. The export presets
include `locale/*.po`. `PlanetWords.apply()` handles local wording from
`data/planet_words.json` when the language or active planet changes.

## How strings get translated

- **Code.** Player-facing strings in GDScript go through `tr("...")`, plurals through
  `tr_n("%d part", "%d parts", n) % n`. In `static func`s use `TranslationServer.translate("...")`
  (and `translate_plural`). `robots/robot.gd` uses a local `_t("...")` for its status line.
- **Format complete sentences.** Translate before substitution so a number can move within
  the sentence. For example, `tr("Clean %d hexes near %s.") % [need, town]`. Keep positional
  arguments in the same order in every language.
- **Data files.** `data/*.json` stay in English. The English text is the msgid and is passed through
  `tr()` where it is shown (`tr(str(def["name"]))`). Formatted data strings (`"Press %d metal bales"`,
  WREN lines with `{name}`) are translated *before* formatting: `tr(str(t["text"])) % n`,
  `tr(line).format({...})`.
- **Sinks.** Toasts (`ui/notify_stack.gd`), subtitles (`ui/subtitles.gd`)
  and cinematic captions (`story/cine.gd`) also pass their text through
  `tr()`, so raw data lines handed to them are translated even when the caller forgot. Translating
  an already-translated string is harmless (it is not a msgid, so it comes back unchanged).
- **Const tables.** `const` arrays/dictionaries cannot call `tr()`. They are translated where they
  are shown, and marked for the extractor with a trailing `# l10n` comment (one line) or a
  `# l10n:begin` / `# l10n:end` block. Dictionary keys are never extracted (they are ids).
- **Controls.** Plain message IDs in labels and buttons follow the current language. On a
  live switch `Settings.apply_language()` also calls `ui/relabel.gd` for already translated
  control properties. Check open panels as well as rebuilt screens.
- **Logic never compares translated text.** Where code used to test display text
  (`why.begins_with("Energy")`), it now compares against the translated prefix or the English
  source (`Robot.status_text()` stays English for logic; `status_label()` is the display copy).

## Extracting strings

For new player text, run `python3 tools/extract_strings.py --missing` at the repository
root. It prints missing simple entries across the project, excluding contexts and plurals.
Select the new lines for this branch. Redirecting into `tools/words/new/` would create or
truncate a JSON file before the extractor reads that same directory.

Save the completed entries as `tools/words/new/NAME.json` with a unique job name.
Use the English text as the key and supply all six translations, following this shape.

```json
{"English": {"de": "", "es": "", "fr": "", "ja": "", "pt_BR": "", "zh_CN": ""}}
```

Replace the empty values before checking. `python3 tools/words/look_up.py "North Quay"`
shows existing translations. Substitute your actual filename for `NAME.json` below.

```sh
python3 tools/words/check.py tools/words/new/NAME.json
python3 tools/extract_strings.py
python3 tools/extract_strings.py --check
python3 tools/l10n_status.py --check
```

The first command requires FontTools. It checks each named file for six values, matching
marks and missing Chinese or Japanese glyphs above U+2E7F. **Without file arguments it
checks zero texts.** Check the count per file and the order of positional arguments.
Extraction rewrites the POT and pseudo-locale and merges the real POs. The two final checks
cover POT freshness and translation gaps respectively. For changes to existing translations,
use the guarded edits described under “Polishing words” below.

The extractor scans the following sources.

- GDScript: `tr`, `atr`, `_t`, `tr_n`, `TranslationServer.translate(_plural)`, plus `# l10n`-marked
  lines and blocks. Scenes (`.tscn`): `text`, `tooltip_text`, `placeholder_text`, `title`.
- JSON: the fields in `JSON_RULES` (`name`, `desc`, `hint`, `text`, `title`, `body`, `lore`,
  `toast`, `prompt`, `hud`, `tagline`, `unit`, `header`, ...), every line pool in
  `wren_lines.json`, the `wren` pools in `events.json`,
  and memory-shard `kind`s. Data-only files (`assets.json`, `steam.json`, tuning files) are skipped.
  When a new JSON file or field is player-facing, add it to `JSON_RULES`.
  A planet's own files are read too: `data/planets/<id>/*.json` (`marks.json`, `odd_finds.json`, ...),
  `data/planets/<id>/fun/`, `planet/planets/<id>/fun_*.json` and `data/wakes/`. The fields of `fun/` and
  `data/wakes/` are in `FOLDER_RULES`. `python3 -m unittest discover -s tests -p test_extract_strings.py` checks it.

Run the extractor after text changes. New word files fill empty entries. Existing translations
survive unless a matching polish edit applies. Removed entries stay at the end of each
`.po` as obsolete `#~` entries. Poedit and Weblate may drop them. Source references
beginning with `#:` tell translators where a string appears.

### Context comments

A `# TRANSLATORS: ...` comment on the line(s) right above a `tr()` call is copied into the POT as
an extracted comment (`#.`), which Poedit, Weblate and Crowdin show next to the string:

```gdscript
# TRANSLATORS: %s is a junk type, e.g. "metal". Shown on the hopper gauge.
label.text = tr("%s bale") % kind
```

For one English word with two meanings, use a context: `tr("Clean", "hex state")` gives a separate
`msgctxt` entry.

## Adding a language

1. Create `locale/xx.po` with just a header (copy `locale/de.po`'s first lines; set `Language: xx`
   and the right `Plural-Forms`, e.g. `nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);` for Russian).
2. Run `python3 tools/extract_strings.py`: every msgid is merged in, empty.
3. Check that the PO path matches `res://locale/xx.po` and the export filter. Leave
   registration to `Settings._load_translation()` so startup reads only the selected translation.
4. Add `["xx", "Name in its own language"]` to `Settings.LANGUAGES` (`autoload/Settings.gd`).
5. When the translation is complete, add `"xx"` to `Settings.SYSTEM_LOCALES` so "System default"
   picks it on a matching OS (`Settings.system_locale_for()` maps `de_AT` to `de`, `pt_PT` to
   `pt_BR`, `zh_Hans_CN` to `zh_CN`; Traditional Chinese stays English). Until then players choose
   it by hand, so an OS in that language never sees a half-translated game.
6. Check fonts (below), then play with `--locale=xx`.

## Translators: working with the PO files

- **Poedit** (desktop): open `locale/xx.po`. Use *Catalog > Update from POT file* with
  `locale/greenfall.pot` if the PO is older than the POT. Save writes the `.po` (and an `.mo`, which
  Godot does not need; it can be deleted).
- **Weblate**: add a component with file mask `locale/*.po`, template `locale/greenfall.pot`, file
  format "gettext PO file", and exclude `locale/pseudo.po`. Weblate's checks for "C format" catch
  broken `%s`/`%d`.
- **Crowdin**: source file `locale/greenfall.pot`, translation path `locale/%two_letters_code%.po`
  (`%locale_with_underscore%` for `pt_BR` and `zh_CN`), ignore `locale/pseudo.po`.

Rules for every translation:

- Keep every placeholder: `%s`, `%d`, `%.1f`, `%%`, `{name}`, `{scoop}`-style key glyph templates,
  and `[b]`/`[color=...]`/`[k]`/`[p]` tags. The order of `%s` may not change in one string (GDScript
  formats by position); if a sentence needs a different order, ask for the string to be split.
  `tests/test_l10n.gd` fails when a translation drops or adds a placeholder.
- For new action hints use `{interact}` where the reader resolves it with `Tutorial.glyphs()`
  or its equivalent. The HUD also formats `%s` with `Settings.glyph("interact")`. If a legacy
  source starts with `E   `, preserve that exact prefix. See `ui/hud.gd` and `tests/test_l10n.gd`.
- Keep `\n` line breaks where the layout needs them; text may be about 35% longer than English
  (the pseudo-locale tests that), much longer will be clipped.
- Keep the logo “GREENFALL”. Look up established names in the catalogue. Place names may
  appear alone or in sentences.

## Reviewing a machine draft

The early drafts used a playful brief. Use the current voice and glossary below for review.
Keep instructions plain. Reserve dry humour for finds, letters, signs and small talk.
Check names against the current catalogue and context.

**Why the entries are not marked `#, fuzzy`.** Godot's PO loader skips fuzzy entries at runtime
(checked on 4.7: a fuzzy entry comes back untranslated), and `tools/extract_strings.py` drops `#,`
flags when it rewrites the files. So the draft status lives in each file's header comment
(`# MACHINE DRAFT ... Reviewed: none yet.`), which the extractor keeps.

Review workflow, per language:

1. Load `locale/xx.po` in Poedit or a Weblate component (setup above). Weblate can mark every
   string "needs editing" on import, which gives reviewers a queue without breaking the game.
2. Review in this order: the UI (`ui/`, `autoload/Settings.gd`, `.tscn` references), story and WREN
   lines (`data/wren_lines.json`, `story/`), then codex, goals and achievements (`data/*.json`).
3. Play with `--locale=xx` and the pseudo checks below; in particular watch buttons and HUD
   labels for overflow (German and French run long) and check the tone of WREN against the brief.
4. Preserve placeholders, legacy prompt prefixes, tags and `\n` breaks. Run `tests/test_l10n.gd`
   for placeholder, prompt, early-game coverage, plural and glyph checks.
5. For `zh_CN` and `ja`, rebuild the subsets if the new text needs missing glyphs.
6. After a full review, update the PO header's review status and report the scope and date
   in the current handoff.

Known draft caveats a reviewer should look at:

- **Part rarity + part name** use one pattern, `{rarity} {part}` with msgctxt "part name"
  (`L10nFmt.part_name()`); fr/es/pt_BR put the adjective after the noun. The rarity adjective is one
  translated word, so it does not agree in gender with every part (the drafts pick one form).
- **Robot traits** (`Cautious`, `Speedy`, ...) fill `" Seems %s."`; `Curious` and `Sleepy` share a
  msgid with an achievement and an eye pose, so one word must fit both.
- **Animal names** fill `"E   take a photo of the %s"` etc.; the drafts avoid gendered articles.
- The "THANK YOU, PATCH" street sign keeps the robot's old name on purpose.
- The token icon is `◆` (U+25C6). The UI fonts lack it; both CJK subsets carry it in their base
  set and are attached as fallbacks in every locale, so it renders everywhere.
- `tools/l10n_merge_draft.py` is the tool the drafts were merged with (it validates placeholders
  between msgid and msgstr); it reads draft TSVs from the untracked `.l10n_work/` folder.

## Filling a content drop

Use the branch JSON workflow above for new simple entries. For a catalogue-wide pass or
context and plural entries, use the keyed draft format below. `test_full_translations_complete`
allows up to 5% missing entries during a content drop. `test_early_game_strings_translated`
allows none for its source list. Use `python3 tools/l10n_status.py --check` for a strict
whole-catalogue result.

1. `python3 tools/extract_strings.py` (new msgids are merged in, empty).
2. `python3 tools/l10n_status.py` prints coverage per language; `--export` writes
   `.l10n_work/todo.tsv` (untracked): every missing string in the keyed draft format, with its
   translator notes and source references. `--missing de` lists one language; `--check` exits 1 on
   any gap.
3. Copy it to `.l10n_work/<lang>_<chunk>.tsv` per language and replace the English after each tab
   (`=msgid<TAB>text`; plurals `=msgid<TAB>P<TAB>form0<TAB>form1`; a msgctxt entry is `=ctx::msgid`).
4. `python3 tools/l10n_merge_draft.py de fr es pt_BR zh_CN ja` merges and checks placeholders,
   brace keys, tags and the `E   ` prefix; then `python3 tools/build_cjk_fonts.py` for zh_CN/ja.

Shared display formats live in `systems/l10n_fmt.gd` (`L10nFmt`): use `reward()` / `amount()` for
"+N <currency>", `part_name()` / `part_label()` for rarity + part, `stat_effect()` for research
lines, instead of joining English words in code.

## Words: voice and glossary (track G10, 8 Dec 2026)

The owner's direction: a professional sci-fi game that does not sound generated; few messages;
plain words a child can read. Rules for every string, in English and in every translation:

- Short and concrete. Say the one fact. No filler, no exclamation mark unless something
  really happened. Dry humour belongs in finds, letters, signs and small talk, never in instructions. Never say what the screen already shows, and never say a thing twice (a WREN
  line must not repeat its card).
- **WREN** is "he" in every language, like Lumi and Juno (Lucas's rule; `tests/test_wren_is_he.gd`). The ark's mind: three hundred years awake, tired, kind. Short whole sentences to
  Lumi (informal address). He says what he sees from up there and what it means to him. He is
  not a mascot: no jokes about himself, no stammering dots (the subtitle's glitch shows the weak
  signal).
- **One name per thing**, and one word for it in each language:

| English | Never | de | fr | es / pt_BR | zh_CN | ja |
|---|---|---|---|---|---|---|
| trash | junk, rubbish, scrap | Müll | déchets | basura / lixo | 垃圾 | ゴミ |
| base | station, hub | Basis | base | base | 基地 | 基地 |
| rocket | shuttle | Rakete | fusée | cohete / foguete | 火箭 | ロケット |
| signal tower | relay | Funkturm | tour radio | (as the .po has it) | 信号塔 | 信号塔 |
| workbench | bench | Werkbank | établi | (as the .po has it) | 工作台 | 作業台 |
| robot, crew | bot, helper, fleet | Roboter | robot | robot / robô | 机器人 | ロボット |
| map | globe, survey | Karte | carte | mapa | 地图 | マップ |
| chest (Lumi's) | compartment, hopper | Brustfach | coffre | (as the .po has it) | 胸舱 | 収納 |
| bale | cube (old mechanic) | Ballen | balle | (as the .po has it) | 捆包 | ベール |
| hex | tile, field | Hexfeld | hexagone | (as the .po has it) | 六角格 | ヘックス |
| pick up (verb) | scoop, grab, salvage | | | | | |

  The drafts still hold the second word in older strings (de Schrott, Hex/Feld, Signalturm; fr
  ferraille, ballot, tour de signal; zh 六边形, 储物舱; ja ガラクタ, マス): bring a string over
  when it is touched.
- **Japanese address.** WREN calls Lumi きみ and himself わたし; Juno says ぼく.
- **Burned, not sold.** The bin and the scale burn trash and bales for money. No text says that a
  bale is sold.
- **Merging two branches' translations.** On a `locale/*.po` conflict run `python3 tools/l10n_union.py`
  (our side, plus every translation only their side has), then the extractor.
- **Polishing words.** Put corrections in a dedicated `tools/words/polish/NAME.json`.
  Under `words`, group rows by language. Each row names the English `id`, optional `ctx`,
  current translation `was` and replacement `now`. `python3 tools/polish_words.py --check`
  checks the edits without writing. The extractor applies translation rows when the entry
  is empty or matches `was`. Verify the resulting PO, since a different existing translation
  is left alone. Running `python3 tools/polish_words.py` without flags also applies English
  edits in source files and runs extraction.
- **Rewording English.** Put `old ==> new` lines in a table and run `python3 tools/reword.py TABLE`
  (whole string literals only, in *.gd, *.tscn and data/*.json), then `tools/extract_strings.py`
  and fill the six languages as in "Filling a content drop". The old translations stay at the end
  of each `.po` as `#~` entries, for reference. Tables applied so far: `docs/qa/words/`.

## Pseudo-locale (testing)

`locale/pseudo.po` is generated from the POT: letters get accents, every string is wrapped in
brackets and padded about 35% longer, e.g. `Scoop junk` -> `[Šçôôþ ĵûñķ ~]`. Placeholders, bbcode
tags and the prompt `E` are left intact. It shows at a glance:

- text that is still plain English was never passed through `tr()`,
- a missing `]` means the text was cut off (layout overflow),
- `?` boxes mean the font lacks a glyph.

Start with `--locale=pseudo`. The picker normally hides the test language. It appears when
that override is active or the saved language is already pseudo (`picker_languages()` in
`ui/settings_panel.gd`). The automated pass below looks for text that skipped translation.

```
godot --headless --path . -- --fresh --autoplay --locale=pseudo --l10n-audit --time-scale=4 --quit-after=200
# -> [l10n-audit] table at exit, also written to screenshots/l10n_audit.txt
```

Dev hook: `--locale=xx` forces any locale for one run (never saved). The setting itself is stored as
`[ui] language` in `user://settings.cfg` (`""` = System default).

## Fonts

- **Interface.** `UITheme.font()` uses Barlow Regular. `UITheme.face()` also provides
  Medium, SemiBold, Bold and two SemiCondensed weights in `ui/fonts/barlow/`.
  `project.godot` sets Barlow Medium as the custom font. Check widths with the weight,
  size, spacing and text scale the control actually uses.
- **Technical labels.** `HoloFrame.mono()` loads `ui/fonts/AnonymousPro-Bold.ttf` and
  falls back to a system monospace face if unavailable.
- **CJK fallback**: `ui/fonts/cjk/NotoSansSC-Subset.otf` (1.6 MB) and `NotoSansJP-Subset.otf`
  (1.7 MB), Noto Sans CJK Regular (OFL 1.1, `ui/fonts/cjk/OFL_NotoSansCJK.txt`). `ui/cjk_fallback.gd`
  (`CJKFallback.apply()`, called from `Settings.apply_language()`) adds both as `fallbacks` on
  `ThemeDB.fallback_font` and `HoloFrame.mono()`. The locale's subset comes first so shared Han characters
  get Japanese or Simplified Chinese glyph shapes. Both are always attached, so the language
  picker shows 简体中文 and 日本語 in every locale.
- **Rebuilding the subsets.** Each subset holds every character its `.po` uses plus a base set
  (kana, CJK punctuation, full-width forms, GB2312 level 1 for SC, JIS X 0208 level 1 for JP), so
  most review edits need no rebuild. If the new text needs a missing glyph, install
  FontTools and the `fonts-noto-cjk` package on Linux. Run `python3 tools/build_cjk_fonts.py`
  and check `test_cjk_glyphs_render` in `tests/test_l10n.gd`.
- **Korean** would need a third subset (index 1, Noto Sans CJK KR, in `tools/build_cjk_fonts.py`).
- **Robot body stencils** (`player/designs/*`, `robots/robot_visual.gd`) use system monospace fonts
  for decals; they are art and stay English.

## What is not translated (yet)

- World signage in 3D: shop signs and banners in `planet/street_dressing.gd`, robot body decals
  (`HAUL`, `SKM-1`, stencils). They read as part of the art.
- Some proper names remain unchanged by design. Check individual entries before translating.
- Developer-only text: logs, `tools/` reports, the Steam status line, store-art renderers.
- The Licenses page parsed from `docs/CREDITS.md` (asset names and authors).

## Language coverage for the store

Check the target interface and subtitle languages against `Settings.LANGUAGES`. For a new
script, including Cyrillic, verify the full character set and the layout in each face before
promising support. Korean needs an additional subset. Store material is localized separately
(see `docs/steam/`).

The existing translations use `de`, `fr`, `es`, `pt_BR`, `zh_CN` and `ja`.
Korean (`ko`) and Russian (`ru`) are possible additions.

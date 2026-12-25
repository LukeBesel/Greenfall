Requested by Lucas

# French, read from beginning to end (job C3)

**Not READY yet: the tests are waiting in the queue and have not run.**

Only `locale/fr.po` changes, and in it only translated lines. Their order, the English lines and the old `#~` entries at the end are untouched.

## What was wrong

All 8,916 French texts were read once beside the English. More than half were read a second time in French only, and that second look found very little.

The file was good for the most part. 303 entries changed:

- 120 by hand: wrong meaning, one thing with two names, word-for-word sentences, and a few lines where part of the English was missing.
- 190 for the French space before `; : ? ! %` and inside `« »`. A normal space there lets a line break put the `?` alone on the next line. Some entries are in both groups.

## The 20 worst lines

| English | Before | After |
|---|---|---|
| Nothing. But it does it all day. | Employé du mois. Il fait quoi de plus que moi ? | Rien. Mais il le fait toute la journée. |
| Frontier Scale | Poste frontière | Balance de la frontière |
| ARK BRIDGE | PONT DE L'ARCHE | PASSERELLE DE L'ARCHE |
| View (the Xbox button) | Vue | Affichage |
| Hover boost | Poussée de vol | Turbo de vol |
| Bales sell for +%d%% | Balles vendues +%d %% | Les balles rapportent +%d %% |
| every bale makes %s× as much! | chaque balle rapportera %s fois son prix ! | chaque balle rapportera %s fois plus ! |
| Hold forward and let the plough do the work. | Maintiens avant et laisse la lame faire le travail. | Maintiens la marche avant et laisse la lame faire le travail. |
| Storm front from the flats. (a sandstorm) | Front orageux venu des plaines. | Front de tempête venu des plaines. |
| Deer | Cerf | Chevreuil |
| Wait, there's someone else on the dial. | Attends, il y a quelqu'un d'autre sur le bouton. | Attends, il y a quelqu'un d'autre sur les ondes. |
| I counted them out again. (the onions) | Je les ai recomptés dehors. | Je les ai ressortis, un par un. |
| They sent it up as men aboard. I think they were joking. Half. | Ils l'ont fait monter comme « gens à bord ». | Ils l'ont fait monter comme « gens à bord ». Je crois qu'ils plaisantaient. À moitié. |
| WREN can't reach Anvil until it stands. | WREN ne peut pas joindre Anvil tant qu'elle n'est pas debout. | Tant que la tour n'est pas debout, WREN ne peut pas joindre Anvil. |
| Lay grass over the bare slag | Pose de l'herbe sur le laitier nu | Pose de l'herbe sur les scories nues |
| Five posts, five new ropes. | Cinq bittes, cinq cordes neuves. | Cinq bollards, cinq cordes neuves. |
| kept the crowd back from the pad | à distance de l'aire d'atterrissage | à distance de l'aire de lancement |
| The old captain steered by the bells | Ce bateau se guidait aux cloches | Le vieux capitaine se guidait aux cloches |
| Relay Ridge is faint. | La Crête du Relais est faible. | On capte mal la Crête du Relais. |
| Skate the ferrymen's knot | Patine le nœud des passeurs | Trace le nœud des passeurs |

## One name for each thing

| English | French |
|---|---|
| trash, bin, scale, bale | déchets, poubelle, balance, balle |
| base, rocket, pad | base, fusée, aire (d'atterrissage) or pas de tir |
| signal tower, workbench, map, star chart | tour radio, établi, carte, carte des étoiles |
| Bot Bay, Locker, Mess Hall | baie à robots, Casier, Réfectoire |
| boost | turbo |
| slag | scories |
| Ark Bridge, Bloom Core, Heirloom, relic | Passerelle de l'Arche, Cœur floral, héritage, relique |
| Garden Mode, photo mode, Requests | mode jardin, mode photo, Demandes |
| ferry on Tidewell and Verdance | ferry (the old boat on Rime stays "bac", as in the place name Passe du Bac) |
| the keeper on Rime | le gardien |
| robot names | stay English, with a plural s: Scrap Cutters, Frost Plows, Dredgers |

The game says "tu" to the player. "Vous" stays only in letters, signs and memos inside the story. Lumi, Juno and WREN are "il".

## Tests

Not run yet, waiting in the queue: `test_l10n`, `test_l10n_fmt`, `test_language_change`, `test_bughunt_language_switch`, `test_planet1_words`, `test_planet_words`, `test_bughunt_codex_text`, `test_keys_in_text`, `test_bughunt_ending_fit`, `test_sale_feedback`, `test_hud`, `test_glim`, `test_command_survey`, `test_fun_street`.

A small script compared the old and the new file: same entries in the same order, same placeholders, tags, line breaks and plurals, old `#~` entries unchanged. It found no problem in the 303 changed entries.

## UNTESTED

- No native speaker has read it.
- Nobody looked at it in the drawn game. Longer texts such as "PASSERELLE DE L'ARCHE" were not checked in their places on the screen.
- needs a review

## Seen, not changed (other files)

- Five texts in `data/parcels/*.json` name the key "E" by its letter, so a gamepad player reads the wrong button.
- The English calls WREN "she" or "her" in two places (`systems/camp/hub_builds.gd`, "Each level makes her clearer", and `data/homeward.json`, "she helped"). `docs/DECISIONS.md` says WREN is male.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

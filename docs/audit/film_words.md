# Reading the films on Ochre, Tidewell, Rime and Anvil

G162 · Source audit at `a09c4e92a151add339ec23735ca949e65b107c4f` · Normal subtitle speed

**There is time to read the story. The camera often moves on first.** In German, 28 of the 50 fixed story and parcel cues finish after their allotted time. Nineteen begin late because the bar is still occupied. None of the 121 film lines needs more than 15 characters per second on the subtitle bar. The largest delay is in Engine Nine. Its last French line starts 9.97 seconds late and finishes 14.16 seconds past the planned end. The last shot can stay up for that.

**The old television actually interrupts its captions.** In Still Broadcasting, 26 of the 42 language and frame combinations lose some full-contrast time, and nine exceed 15 characters per second. The worst is the Spanish seed swap, at 18.48. Both longer subtitle settings already let every frame finish.

These are calculations from the checked-in translations and the player code. No time was measured in Godot. Skips, pauses, loading, unrelated speech at the start, frame rounding and screen width are outside this estimate. The picture notes follow the shot directions and stage changes in source. The tables count available lines, including alternatives. A single playthrough hears fewer.

## What to change first

1. Give Still Broadcasting a readable minimum even at Normal. In `story/tv_broadcast.gd` lines 88–98, use the larger of 3.6 and the longest translated `Subtitles.total_time` at the selected speed. The longest frame at Normal needs 5.61 seconds by that rule in Spanish and 5.00 in German. A separate duration per frame would keep the short signal loss brief. The current fixed clock would need cumulative frame boundaries for that change.
2. Shorten the three closing lines on Engine Nine together. The last line alone inherits 8.10 seconds of delay in English and 6.24 in German. Keep the kindness and the missing gardens. Let the lamps show that the neighbours have switched them on.
3. Give Tidewell’s gardeners their request during the relay. Keep the short reassurance at the end. On Rime, shorten the first two Tracks lines so Marit’s arrival lands before the fade. On Anvil’s parcel, keep the wet paint that explains why this pot matters.
4. Keep directions, descriptions of sounds and any clues that would be easy to miss with reduced motion. Check a real playthrough in French, German and Japanese before cutting a quiet closing beat.

## How to read the numbers

Each language cell is **seconds at full contrast / characters per second**. For example, `4.06/12.8` gives 52 characters 4.06 seconds. The slot is the script’s time from this cue to the next, or to the end of the planned picture. It includes any deliberate pause in that interval. **+** means the last page is still up or fading when the slot ends, including accumulated delay. **!** means the TV replaces the caption before its full hold ends. A late cue on a normal film keeps its reading time. A turn marked **Wait** waits for speech and a turn marked **Play** depends on player input.

The 121 distinct film lines comprise 38 story and finish cues, 12 parcel lines, 36 construction lines and 35 lines or alternatives at Tidewell’s Pan Light. WREN has 116. Ruth’s four log entries and Anvil’s closing caption use narration. Six photo labels and six TV captions are listed separately. The table compares a normal play with signal, subtitles enabled, an empty bar on entry and no skip. WREN usually needs the local tower. `story/wren.gd` lines 218–230 gate the signal. The parcels grant their own pass and Rime’s finish explicitly checks for a live signal.

| Language | After slot / 50 | Start delayed / 50 | After camera / 36 | Fastest film CPS | Longest watch turn s |
| --- | ---: | ---: | ---: | ---: | ---: |
| English | 20 | 15 | 0 | 14.29 | 10.16 |
| German | 28 | 19 | 0 | 14.29 | 11.09 |
| Spanish | 21 | 15 | 0 | 14.29 | 10.93 |
| French | 27 | 17 | 2 | 14.29 | 11.20 |
| Brazilian Portuguese | 22 | 14 | 1 | 14.29 | 13.40 |
| Japanese | 33 | 21 | 3 | 6.10 | 13.26 |
| Simplified Chinese | 21 | 12 | 0 | 6.10 | 8.85 |

“After slot” compares both the next cue and, for a closing line, the planned end. “Start delayed” counts any positive wait for a previous cue, including the gap. The 36 construction scenes each have one line. “After camera” counts those still on the bar when the camera path ends. The watch column includes fades and internal gaps. Fractions close to a frame should be checked in play.

### How far the last line extends beyond the planned picture

Seconds to the end of the final fade on the bar, with zero where it already finished. This is the extra time the line needs relative to its last slot. A scene may already have a fade or a separate wait before `Cine.end`.

| Last cue | Film | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| OL.3 | Sam’s lamps | 0.21 | 3.51 | 0.82 | 0.76 | 0.16 | 2.89 | 0.04 |
| OH.3 | Last haul | 0.43 | 3.62 | 3.67 | 1.20 | 3.73 | 3.49 | 2.99 |
| TA.3 | Harbour answer | 6.19 | 9.30 | 6.83 | 9.54 | 9.12 | 9.34 | 4.24 |
| RT.3 | Tracks | 5.05 | 6.28 | 3.68 | 8.20 | 3.29 | 6.69 | 0.82 |
| RH.3 | The hall | 0.00 | 1.66 | 0.00 | 1.11 | 0.00 | 1.15 | 0.00 |
| RL.3 | Lake voice | 0.00 | 1.79 | 0.00 | 1.70 | 0.00 | 10.06 | 0.00 |
| RN.3 | Long night | 1.57 | 4.98 | 1.08 | 7.45 | 1.35 | 6.55 | 0.01 |
| RF.3 | Lake at 100% | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 |
| AE.4 | Engine Nine | 11.74 | 10.26 | 11.57 | 14.16 | 5.94 | 9.00 | 3.30 |
| AS.5 | Night shift | 0.00 | 3.02 | 2.56 | 3.68 | 2.64 | 3.73 | 0.00 |
| AL.4 | Home light | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.74 | 0.36 |
| AF.1 | Furnace at 100% | 0.21 | 0.54 | 0.70 | 0.70 | 0.10 | 0.28 | 0.28 |
| OP.3 | Parcel from verdance | 0.63 | 0.57 | 0.46 | 2.11 | 0.79 | 3.34 | 3.58 |
| TP.3 | Parcel from ochre | 1.96 | 3.12 | 1.27 | 2.79 | 1.30 | 4.35 | 0.44 |
| RP.3 | Parcel from tidewell | 0.35 | 0.79 | 0.63 | 0.90 | 0.52 | 0.61 | 0.13 |
| AP.3 | Parcel from rime | 5.31 | 5.70 | 4.75 | 6.18 | 2.66 | 5.91 | 1.26 |

### What the player already does

- `story/cine.gd` lines 192–245 sends speech and narration to one bar. At Normal, `hold` keeps the shot schedule. On Longer and Twice as long, it waits up to **20 extra seconds per hold** for the current speech. On all three settings, `end` can wait up to **25 seconds × the stay multiplier** before restoring play. A normal uninterrupted Engine Nine ending fits inside this wait in every language. The fixed 5.4-second holds on its earlier shots gain the extra wait at the two slower settings. Even the French third cue at 2× needs only 20.53 seconds from its own start, plus at most 0.45 seconds of gap after the preceding cue. The hold can provide 25.4.
- A camera tween, a manually timed loop or a fade may proceed while the words are still on the bar. On Tracks and in the hall the camera can go black for 0.7 seconds before the final wait. Lake voice allows 0.6 seconds after it starts fading. The last words can therefore be readable over black. The Anvil finish has a separate 1.6 seconds × stay on its last picture before the fade, enough for its largest Normal excess of 0.70 seconds.
- The old TV uses `Subtitles.film_slot` for its fixed frame step. The function returns the planned time at Normal. At 1.5× and 2× it considers the complete translated subtitle length. The TV takes the maximum across its six frames. The setting is under **Subtitles stay** in `ui/access_rows.gd`, with multipliers from `systems/access.gd`.

## Shot notes and wording options

The following are proposals for a later writing pass. The game text and timings stay unchanged here. The proposed seconds include both fades, plus 0.45 seconds of space before another line in the same sequence. Each option fits its own slot from a free bar. An earlier overrun can still delay it. Test grouped changes together.

| Cue | English proposal | German proposal | EN s | DE s | Slot s |
| --- | --- | --- | ---: | ---: | ---: |
| AE.2 | They waited for the train, I think. | Sie haben wohl auf den Zug gewartet. | 4.18 | 4.23 | 5.4 |
| AE.3 | A line a night. He never called it kindness. | Jede Nacht eine Zeile. Güte nannte er es nie. | 4.67 | 4.73 | 5.4 |
| AE.4 | Three hundred pots. Five gardens. Let’s find the rest. | Dreihundert Töpfe. Fünf Gärten. Suchen wir den Rest. | 4.77 | 4.66 | 5.4 |
| TA.1 | Sent. The gardeners wanted a keeper, Lumi. | Gesendet. Die Gärtner suchten jemanden, Lumi. | 4.56 | 4.73 | 6.5 |
| TA.2 | Now the mangroves have you. | Nun haben die Mangroven dich. | 3.74 | 3.85 | 4.2 |
| TA.3 | The sea has time. So do we. | Das Meer hat Zeit. Wir auch. | 3.29 | 3.34 | 4.2 |
| RT.1 | Cold and dry. She knew how to make wood last. | Kalt und trocken. Sie wusste, wie Holz lange hält. | 4.73 | 5.00 | 7.6 |
| RT.2 | Studded boots beside hers, all the way back to the pads. | Nagelstiefel neben ihren. Bis zu den Landeplätzen. | 5.33 | 5.00 | 6.4 |
| RT.3 | Marit came for her. Good. I’ve wondered for years. | Marit holte sie ab. Gut. Ich fragte mich das jahrelang. | 4.55 | 4.83 | 6.4 |
| RL.2 | You asked each night. I said tomorrow. Today is tomorrow. | Du fragtest jeden Abend. Ich sagte morgen. Heute ist morgen. | 5.39 | 5.55 | 6.0 |
| RN.2 | Eleven years of this. Just to keep something green. | Elf Jahre, Nacht für Nacht. Damit hier etwas wächst. | 5.06 | 5.11 | 5.2 |
| RN.3 | I said long, Lumi. I never said bad. | Lang, Lumi. Von schlecht habe ich nichts gesagt. | 3.78 | 4.44 | 5.2 |
| AS.5 | That far window. Did it just wink at us? | Das Fenster in der Ferne. Hat es uns zugeblinzelt? | 4.00 | 4.55 | 6.2 |
| AP.2 | That last pot is new, Lumi. | Der letzte Topf ist neu, Lumi. | 3.74 | 3.90 | 4.6 |
| AP.3 | Wet paint. Someone wants one more plant. | Frische Farbe. Noch Platz für eine Pflanze. | 4.00 | 4.17 | 4.6 |
| AF.1 | The last furnace is out. | Der letzte Ofen ist aus. | 3.12 | 3.12 | 4.4 |
| OL.3 | A light to walk to, even in the dust. | Ein Licht, das auch im Staub den Weg zeigt. | 3.84 | 4.17 | 5.0 |
| OH.3 | Rest now, OH-7. We’ll leave the lights on. | Ruh dich aus, OH-7. Wir lassen das Licht an. | 4.11 | 4.22 | 5.0 |
| TV.3 | FIVE WORLDS SPENT. WASTE STAYS. | FÜNF WELTEN LEER. MÜLL BLEIBT. | 3.51 | 3.45 | 3.6 |

For the longest TV caption in Spanish, **SÁBADO, TRUEQUE DE SEMILLAS** keeps the day and the event. The full localized heading also names the old town and its bloom. If those are essential, preserve the heading and let the frame last longer.

### Ochre

- **OL** uses `data/planets/ochre/story.json` → `lamps`. In `planet/planets/ochre/ochre_lamp_switch.gd` lines 142–177, the first beam gets 3.2 seconds before a 15-second sweep. The next cue is 5 seconds into the sweep, and the last gets 5 seconds. “Here it comes” adds little once the beam is visible. The detail that Sam can stop counting is worth keeping.
- **OH** uses `load_42`, one line every 5 seconds in `ochre_last_haul.gd` lines 619–636. A reward repeats the delivery after the film. Keep the lizard signature and the offer to rest. **OP** is the windbreak from Verdance. The sheltered ground is visible, while the comparison with Lumi next spring gives it a future.
- The 100% pit and spring film in `story/finish/ochre_finish.gd` has no speech. The restoration notice and letter follow it. Sam’s camera labels appear separately below.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| OL.1 | Here it comes. | 8.2 | 2.50/5.6 | 2.50/7.2 | 2.50/4.0 | 2.50/4.0 | 2.50/2.8 | 2.50/2.8 | 2.50/1.2 |
| OL.2 | Every road on Ochre, Sam. You can stop counting now. | 10.0 | 4.06/12.8 | 4.67/13.5 | 4.45/13.3 | 4.45/13.3 | 4.34/13.1 | 4.80/6.0 | 4.80/6.0 |
| OL.3 | Whoever is out there in the dust, there is a light to walk to. | 5.0 | 4.61/13.4+ | 6.86/11.8+ | 5.22/14.0+ | 5.16/14.0+ | 4.56/13.4+ | 6.24/5.0+ | 4.44/5.9+ |
| OH.1 | New page in his log. Load 42: delivered. | 5.0 | 3.40/11.8 | 4.61/13.4+ | 3.79/12.4 | 4.39/13.2 | 3.79/12.4 | 4.44/5.9+ | 3.96/5.6 |
| OH.2 | Signed for by one lizard. | 5.0 | 2.58/9.7 | 3.24/11.4 | 2.69/10.1 | 2.74/10.2 | 3.13/11.2 | 3.12/5.1 | 2.50/3.6 |
| OH.3 | No more orders, OH-7. You can rest now. We'll leave the lights on. | 5.0 | 4.83/13.7+ | 6.97/11.9+ | 7.02/12.0+ | 5.60/14.3+ | 7.08/12.0+ | 6.84/5.3+ | 6.34/4.9+ |
| OP.1 | Listen, Lumi. The wind stopped. | 4.6 | 2.91/10.7 | 3.29/11.6 | 3.13/11.2 | 3.13/11.2 | 2.74/10.2 | 3.12/5.1 | 2.52/4.4 |
| OP.2 | Trees from Verdance, on Ochre. They will be taller than you by spring. | 4.6 | 5.05/13.9+ | 4.83/13.7+ | 4.89/13.7+ | 5.60/14.3+ | 5.16/14.0+ | 6.72/5.2+ | 6.72/5.2+ |
| OP.3 | Something can grow behind them now. | 4.6 | 3.13/11.2+ | 3.29/11.6+ | 3.13/11.2+ | 4.06/12.8+ | 3.18/11.3+ | 3.12/5.1+ | 3.36/5.1+ |

**Construction.** O1 The Night Sun, O2 The Palm House, O3 The Long Slide.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| O1.1 | That is a deep hole for a lamp. | 5.8 | 2.91/10.7 | 3.29/11.6 | 3.29/11.6 | 3.51/12.0 | 3.35/11.7 | 3.48/5.2 | 2.64/4.5 |
| O1.2 | I can see it from up here now. | 6.8 | 2.85/10.5 | 3.35/11.7 | 2.74/10.2 | 2.80/10.4 | 2.80/10.4 | 3.12/5.1 | 2.76/4.7 |
| O1.3 | The whole mine fits in one window from there. | 6.8 | 3.68/12.2 | 3.68/12.2 | 3.73/12.3 | 3.90/12.6 | 3.35/11.7 | 4.20/5.7 | 3.36/5.1 |
| O1.4 | Ochre has three suns tonight, Lumi. | 11.3 | 3.13/11.2 | 3.40/11.8 | 3.40/11.8 | 3.18/11.3 | 3.35/11.7 | 4.20/5.7 | 3.72/5.4 |
| O2.1 | Every pane was sand once. | 7.2 | 2.58/9.7 | 2.80/10.4 | 2.91/10.7 | 3.18/11.3 | 2.63/9.9 | 3.36/5.1 | 2.52/4.4 |
| O2.2 | It got out. I think it likes the yard. | 10.0 | 3.29/11.6 | 3.68/12.2 | 3.57/12.1 | 4.06/12.8 | 3.29/11.6 | 4.08/5.6 | 3.12/5.1 |
| O2.3 | The miners never saw this much green. | 8.2 | 3.24/11.4 | 3.68/12.2 | 3.24/11.4 | 3.57/12.1 | 3.35/11.7 | 6.70/4.8+ | 2.76/4.7 |
| O3.1 | I would hold on, if I had hands. | 11.3 | 2.96/10.8 | 3.84/12.5 | 3.07/11.1 | 3.40/11.8 | 3.02/10.9 | 4.08/5.6 | 2.64/4.5 |
| O3.2 | Go on. One more time. | 10.8 | 2.50/8.4 | 2.50/8.0 | 2.50/7.6 | 2.50/9.2 | 2.58/9.7 | 2.50/3.2 | 2.50/3.2 |

### Tidewell

- **TA** uses `data/planets/tidewell/story.json` → `answer`. At the end of the route all 12 main bases have been visited and woken. In `planet/planets/tidewell/harbour_answer.gd` lines 107–142, line one starts on the second of 11 island replies. Ten 0.45-second holds and 2 seconds of listening give it 6.5 seconds. With a different number of replying islands, use `2 + 0.45 × (replies − 1)`. Below two replies the first line is never called. The two remaining holds are 4.2 seconds each. The visible relay already shows island after island responding.
- **TP** is the lens from Ochre. The rotating light is visible. Its ability to run unattended every night adds information. The earlier fitting scene ends before the `evening` lines in `story/parcels/tidewell_lens.gd` lines 398–407.
- The six shots at 100% have no speech in `finish_film.gd`. The three lines under `finish` in the planet’s story are follow-up radio in `sea_lines.gd`.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TA.1 | Sent. Listen, the masts are passing it on, island to island: someone is here. | 6.5 | 5.44/14.2 | 7.72/10.6+ | 5.60/14.3 | 5.38/14.1 | 7.77/10.6+ | 6.96/5.3+ | 4.92/6.1 |
| TA.2 | The gardeners asked for one thing, Lumi. Somebody to look after the mangroves. Now they have you. | 4.2 | 7.99/12.0+ | 8.12/12.8+ | 7.94/12.4+ | 10.02/11.4+ | 7.77/12.1+ | 8.52/5.8+ | 6.82/4.8+ |
| TA.3 | The rest of the sea can take its time. So can we. | 4.2 | 3.90/12.6+ | 3.57/12.1+ | 4.45/13.3+ | 4.17/12.9+ | 3.68/12.2+ | 3.96/5.6+ | 3.12/5.1+ |
| TP.1 | Look at that, Lumi. They were all still there, waiting for a light. | 4.6 | 4.89/13.7+ | 5.55/14.2+ | 4.12/12.9+ | 5.00/13.8+ | 4.34/13.1+ | 4.80/6.0+ | 3.96/5.6 |
| TP.2 | It will go round by itself, every night. | 4.6 | 3.40/11.8+ | 3.57/12.1+ | 2.52/9.5 | 3.35/11.7+ | 3.07/11.1 | 3.36/5.1+ | 2.52/4.4 |
| TP.3 | Glass from Ochre. Whoever is out there can find the way home now. | 4.6 | 4.78/13.6+ | 5.11/13.9+ | 5.27/14.0+ | 5.55/14.2+ | 5.00/13.8+ | 6.24/5.0+ | 4.44/5.9+ |

**Construction.** T1 The Rain Tree, T2 The Reef Hall, T3 The Kite Flight.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| T1.1 | Those pipes used to carry silt. | 5.8 | 2.91/10.7 | 3.35/11.7 | 3.02/10.9 | 3.24/11.4 | 2.58/9.7 | 3.60/5.3 | 2.64/4.5 |
| T1.2 | The water takes the long way down. | 6.8 | 3.07/11.1 | 3.57/12.1 | 3.02/10.9 | 3.13/11.2 | 3.24/11.4 | 2.88/4.9 | 2.50/2.8 |
| T1.3 | You can stand behind the rain now, Lumi. | 10.3 | 3.40/11.8 | 3.73/12.3 | 3.79/12.4 | 4.06/12.8 | 3.57/12.1 | 3.48/5.2 | 3.48/5.2 |
| T1.4 | It has never once been late with the rain. | 11.3 | 3.51/12.0 | 3.29/11.6 | 3.24/11.4 | 3.51/12.0 | 3.02/10.9 | 3.48/5.2 | 2.52/4.4 |
| T2.1 | Somebody built a boat upside down. It still holds water. | 7.6 | 4.28/13.1 | 4.89/13.7 | 4.56/13.4 | 5.05/13.9 | 5.05/13.9 | 4.68/6.0 | 3.12/5.1 |
| T2.2 | You can walk under the sea now. Your feet stay dry. | 7.8 | 4.01/12.7 | 5.00/13.8 | 4.12/12.9 | 4.34/13.1 | 4.23/13.0 | 3.84/5.5 | 3.48/5.2 |
| T2.3 | The jellyfish have the best view. They have not said so. | 8.0 | 4.28/13.1 | 4.72/13.6 | 4.01/12.7 | 4.39/13.2 | 4.23/13.0 | 6.96/5.3+ | 2.88/4.9 |
| T3.1 | It has no engine. I checked twice. | 11.3 | 3.07/11.1 | 3.90/12.6 | 3.57/12.1 | 3.68/12.2 | 3.07/11.1 | 3.12/5.1 | 2.88/4.9 |
| T3.2 | The flags say something. Probably hello. | 11.3 | 3.40/11.8 | 3.73/12.3 | 3.62/12.2 | 4.23/13.0 | 3.95/12.7 | 3.72/5.4 | 3.00/5.0 |

#### Tidewell’s Pan Light watch

In `planet/planets/tidewell/wind_watch.gd` lines 122–237 and 270–325, **WO** gives two opening lines or the third on resuming. **WR** gives alternative steering reminders and the first group’s reassurance. **WT, WA, WW, WB** are terns, raft, whales and boat. Lines 1–3 of each are alternatives for left, right or ahead. Line 4 follows contact. Line 5 follows arrival. **WJ** contains Ruth’s three intervals and morning log. **WL** is the horizon before the boat, and **WD** is dawn.

The first direction can begin when the 1.6-second search counter runs out. A follow-up is possible after another 15 seconds, then at 13-second intervals when the bar is free and the target remains unlit. The light must stay on a target for over 0.5 seconds for the contact line. Entry and steering lines can queue behind one another. The four minimum times in the light in `wind_watch.json` are 26, 29, 30 and 31 seconds. These values set rescue progress. Dialogue can come at different points during the rescue.

For a **Wait** line, `_say` waits for quiet, sends the line, holds 0.4 seconds and waits for quiet again. Each `_quiet` has a 14-second bound. At Normal even the long Portuguese boat return needs only 13.40 seconds from a free bar. At slower settings the extra wait in `Cine.hold` applies too. Keep the steering information. WL.2 repeats the lit horizon, but it connects the lamps with the player’s earlier work. WB.5 explains why an empty boat matters. Ruth’s habit of counting twice is the payoff to the first log.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| WO.1 | The tide is over the flats. From up here it is all sea. | Wait | 4.23/13.0 | 4.45/13.3 | 4.34/13.1 | 4.28/13.1 | 4.06/12.8 | 4.44/5.9 | 3.72/5.4 |
| WO.2 | Anyone who is still out there will look for this light. You turn it, Lumi. I will listen. | Wait | 7.77/11.3 | 7.99/11.3 | 5.00/13.8 | 7.44/11.0 | 5.55/14.2 | 8.04/5.6 | 4.44/5.9 |
| WO.3 | Still blowing. Somebody is still out there. | Wait | 3.57/12.1 | 3.46/11.9 | 3.73/12.3 | 3.68/12.2 | 3.73/12.3 | 3.36/5.1 | 2.64/4.5 |
| WR.1 | Further left. | Play | 2.50/5.2 | 2.50/7.2 | 2.50/7.6 | 2.50/5.6 | 2.50/8.4 | 2.50/2.0 | 2.50/1.6 |
| WR.2 | Further right. | Play | 2.50/5.6 | 2.50/7.6 | 2.50/6.8 | 2.50/5.6 | 2.50/8.0 | 2.50/2.0 | 2.50/1.6 |
| WR.3 | You are nearly on them. | Play | 2.50/9.2 | 2.50/6.8 | 2.50/7.6 | 2.50/6.4 | 2.50/7.6 | 2.50/3.6 | 2.50/2.4 |
| WR.4 | They are waiting for the light. There is no hurry. | Play | 3.95/12.7 | 3.40/11.8 | 3.24/11.4 | 3.46/11.9 | 3.51/12.0 | 3.72/5.4 | 2.52/4.4 |
| WT.1 | Listen. Terns, somewhere to the left. | Play | 3.24/11.4 | 3.29/11.6 | 3.24/11.4 | 3.57/12.1 | 4.12/12.9 | 3.12/5.1 | 2.76/4.7 |
| WT.2 | Listen. Terns, somewhere to the right. | Play | 3.29/11.6 | 3.35/11.7 | 3.13/11.2 | 3.57/12.1 | 4.06/12.8 | 3.12/5.1 | 2.76/4.7 |
| WT.3 | Listen. Terns, straight ahead. | Play | 2.85/10.5 | 3.02/10.9 | 3.07/11.1 | 3.07/11.1 | 3.40/11.8 | 3.36/5.1 | 2.52/4.4 |
| WT.4 | They see it. Keep the light on them and they will follow it in. | Play | 4.67/13.5 | 4.78/13.6 | 4.45/13.3 | 5.33/14.1 | 4.61/13.4 | 4.44/5.9 | 3.84/5.5 |
| WT.5 | Eight terns on the railing. They do not look grateful. Terns never do. | Wait | 5.05/13.9 | 7.30/12.2 | 7.19/12.1 | 8.01/12.7 | 5.60/14.3 | 6.84/5.3 | 4.44/5.9 |
| WA.1 | A small lamp, far to the left. That is no star. | Play | 3.79/12.4 | 3.95/12.7 | 4.39/13.2 | 4.34/13.1 | 3.95/12.7 | 3.96/5.6 | 3.72/5.4 |
| WA.2 | A small lamp, far to the right. That is no star. | Play | 3.84/12.5 | 4.01/12.7 | 4.28/13.1 | 4.34/13.1 | 3.90/12.6 | 3.96/5.6 | 3.72/5.4 |
| WA.3 | A small lamp, straight ahead. That is no star. | Play | 3.73/12.3 | 3.90/12.6 | 4.12/12.9 | 4.28/13.1 | 3.84/12.5 | 4.08/5.6 | 3.36/5.1 |
| WA.4 | Two Skimmers on a raft. They were told to be home by four. | Play | 4.39/13.2 | 4.67/13.5 | 4.78/13.6 | 5.11/13.9 | 4.78/13.6 | 4.92/6.1 | 4.20/5.7 |
| WA.5 | The raft is in. Both of them say this was the plan. | Wait | 4.01/12.7 | 3.90/12.6 | 4.23/13.0 | 4.56/13.4 | 4.12/12.9 | 4.44/5.9 | 3.48/5.2 |
| WW.1 | Something is breathing, to the left. Slow, and very large. | Play | 4.39/13.2 | 3.68/12.2 | 3.90/12.6 | 4.06/12.8 | 4.83/13.7 | 4.32/5.8 | 3.48/5.2 |
| WW.2 | Something is breathing, to the right. Slow, and very large. | Play | 4.45/13.3 | 3.73/12.3 | 3.79/12.4 | 4.06/12.8 | 4.78/13.6 | 4.32/5.8 | 3.48/5.2 |
| WW.3 | Something is breathing, straight ahead. Slow, and very large. | Play | 4.56/13.4 | 3.90/12.6 | 3.84/12.5 | 4.28/13.1 | 4.94/13.8 | 4.80/6.0 | 3.72/5.4 |
| WW.4 | A mother and her calf. The calf follows the light, and she follows the calf. | Play | 5.38/14.1 | 5.33/14.1 | 4.78/13.6 | 5.11/13.9 | 4.94/13.8 | 6.82/5.1 | 4.20/5.7 |
| WW.5 | They will rest here, out of the wind. Bram once said it was a rock. It was not a rock. | Wait | 7.39/11.5 | 8.07/12.8 | 7.94/11.7 | 8.40/13.0 | 7.83/11.9 | 7.30/5.1 | 4.68/6.0 |
| WB.1 | Wait. Very far out, to the left. Something is blinking. | Play | 4.23/13.0 | 3.90/12.6 | 3.90/12.6 | 4.12/12.9 | 4.50/13.3 | 4.20/5.7 | 3.60/5.3 |
| WB.2 | Wait. Very far out, to the right. Something is blinking. | Play | 4.28/13.1 | 3.95/12.7 | 3.79/12.4 | 4.12/12.9 | 4.45/13.3 | 4.20/5.7 | 3.60/5.3 |
| WB.3 | Wait. Very far out, straight ahead. Something is blinking. | Play | 4.39/13.2 | 4.12/12.9 | 3.84/12.5 | 4.34/13.1 | 4.61/13.4 | 4.32/5.8 | 3.84/5.5 |
| WB.4 | It answers us. Three short. That is the mail boat's lantern. | Play | 4.50/13.3 | 4.78/13.6 | 4.83/13.7 | 5.16/14.0 | 5.44/14.2 | 3.96/5.6 | 3.72/5.4 |
| WB.5 | She slipped her rope, and there is nobody aboard. Olga's lantern still answers this light. She came home by it. | Wait | 8.45/13.0 | 9.44/13.6 | 9.17/13.4 | 8.95/13.3 | 10.70/12.1 | 10.56/5.3 | 7.08/5.4 |
| WJ.1 | Ruth's log: "Counted the lights this evening. Eleven boats, all in. I counted twice, because I like the number." | Wait | 8.51/13.1 | 8.84/13.2 | 9.28/13.5 | 9.55/13.6 | 8.78/13.2 | 8.40/5.7 | 7.20/5.4 |
| WJ.2 | Ruth's log: "Bad night. Ten in by one o'clock. The eleventh wanted to finish his soup first." | Wait | 7.46/12.3 | 7.79/12.6 | 7.57/12.4 | 8.07/12.8 | 7.96/12.7 | 8.52/5.8 | 6.60/5.2 |
| WJ.3 | Ruth's log: "They ask why I sit up. I ask them who else would count." | Wait | 5.00/13.8 | 7.30/12.2 | 7.52/12.4 | 7.74/12.5 | 6.86/11.8 | 7.44/5.4 | 4.80/6.0 |
| WJ.4 | Ruth's log: "Morning. All in. I am going to bed." | Wait | 3.90/12.6 | 4.06/12.8 | 4.72/13.6 | 4.61/13.4 | 4.06/12.8 | 3.96/5.6 | 3.84/5.5 |
| WL.1 | Lower the light a moment. Look at the horizon. | Wait | 3.73/12.3 | 3.79/12.4 | 3.51/12.0 | 3.84/12.5 | 3.73/12.3 | 3.60/5.3 | 2.88/4.9 |
| WL.2 | Those are the islands you made ready. Every lamp is still burning. | Wait | 4.83/13.7 | 5.16/14.0 | 4.89/13.7 | 5.11/13.9 | 5.00/13.8 | 4.32/5.8 | 3.48/5.2 |
| WL.3 | And one more. The Far Light is with us tonight. | Wait | 3.79/12.4 | 4.23/13.0 | 4.17/12.9 | 4.34/13.1 | 4.01/12.7 | 3.96/5.6 | 3.12/5.1 |
| WD.1 | The wind is going round. That was the worst of it. | Wait | 3.95/12.7 | 3.35/11.7 | 3.79/12.4 | 3.07/11.1 | 3.35/11.7 | 4.56/5.9 | 2.88/4.9 |

### Rime

The first four scenes read `data/planets/rime/story.json` in `planet/planets/rime/tales/`. **RT** is `tracks.gd` lines 577–595. The first 6.2-second view has another 0.6 and 0.8 seconds of transition. The snowy tracks are visible, but the boots identify a second person. **RH** is `hall.gd` lines 905–932. Its first 7.5 seconds lead into 0.8 and 3.0 seconds of transition. The last 7-second cue has 2.5 seconds of quiet. Keep the joke about the sky sending a bill.

**RL** is `lake.gd` lines 1167–1192. Each cue spans 3.4 plus 2.6 seconds, with 2 extra seconds on the last. The first two pictures actually change after 3.4 seconds, so the next shot may carry the previous line even without a +. Keep the promise about tomorrow. **RN** is `long_night.gd` lines 569–585, at 5.2 seconds each. The glasshouse shows the morning effect. The eleven years give the caretaker’s work meaning. **RP** is the parcel from Tidewell.

**RF** uses `rime_finish.gd` lines 53–57, 1367–1371 and 1432–1436. The six shots in `data/planets/rime/finish.json` total 48 seconds. The cues are at 1.8, 17.5 and 32.5. The second repeats the lake sound but answers a question from the first line and helps a player without sound. No timing cut is needed.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| RT.1 | She put it where it is cold and dry, so that the wood would keep. It kept. | 7.6 | 5.27/14.0 | 7.99/11.8+ | 5.33/14.1 | 7.11/11.3+ | 4.67/13.5 | 6.84/5.3+ | 4.44/5.9 |
| RT.2 | Look at the snow outside. Two lines go back to the pads. Nailed boots, right beside hers. | 6.4 | 7.24/12.2+ | 8.78/13.2+ | 8.29/12.9+ | 8.84/13.2+ | 7.90/12.7+ | 7.32/5.5+ | 6.36/5.0+ |
| RT.3 | So Marit came to fetch her. Good. I have wondered about that for a very long time. | 6.4 | 6.86/11.8+ | 5.11/13.9+ | 5.49/14.2+ | 6.80/11.8+ | 5.49/14.2+ | 7.08/5.2+ | 4.56/5.9+ |
| RH.1 | Once a year they sat here and nobody talked about work. There is no memo about it. | 11.3 | 6.86/11.8 | 7.79/12.6 | 7.30/12.2 | 7.66/12.4 | 8.01/12.7 | 8.52/5.8 | 6.60/5.2 |
| RH.2 | This is the sky they came out to look at. It never sent anyone a bill. | 7.0 | 5.05/13.9 | 7.24/12.2+ | 5.05/13.9 | 6.97/11.9+ | 5.38/14.1 | 7.20/5.3+ | 4.44/5.9 |
| RH.3 | The door stays open. If anyone comes back, they will see the light from the ridge. | 9.5 | 7.06/11.5 | 7.17/11.7+ | 5.22/14.0 | 6.89/11.8+ | 4.78/13.6 | 6.70/4.9+ | 4.56/5.9 |
| RL.1 | There. It groans a little, and then it talks. I had almost forgotten. | 6.0 | 5.00/13.8 | 5.16/14.0 | 5.05/13.9 | 5.00/13.8 | 4.83/13.7 | 6.24/5.0+ | 4.32/5.8 |
| RL.2 | You asked me every night, Lumi. I always said tomorrow. This is tomorrow. | 6.0 | 5.22/14.0 | 7.55/11.5+ | 5.27/14.0 | 7.63/12.5+ | 5.05/13.9 | 8.04/5.6+ | 4.80/6.0 |
| RL.3 | We can stay a while. Nobody is waiting, and it has a lot to say. | 8.0 | 4.72/13.6 | 5.33/14.1+ | 5.49/14.2 | 5.33/14.1+ | 5.33/14.1 | 8.88/4.8+ | 4.32/5.8 |
| RN.1 | There. They think it is morning. | 5.2 | 2.96/10.8 | 2.91/10.7 | 2.80/10.4 | 3.40/11.8 | 3.07/11.1 | 3.72/5.4 | 2.50/4.0 |
| RN.2 | He did this every night for eleven years, so that something here would be green. | 5.2 | 5.60/14.3+ | 5.05/13.9+ | 5.22/14.0+ | 7.08/12.0+ | 5.33/14.1+ | 6.72/5.2+ | 4.56/5.9 |
| RN.3 | I said it was a long night, Lumi. I never said it was a bad one. | 5.2 | 4.72/13.6+ | 7.63/12.5+ | 4.61/13.4+ | 7.02/12.0+ | 4.78/13.6+ | 6.48/5.1+ | 4.20/5.7+ |
| RF.1 | You used to ask me what a lake sounds like. Listen. | 15.7 | 4.01/12.7 | 4.34/13.1 | 3.90/12.6 | 3.79/12.4 | 3.51/12.0 | 4.44/5.9 | 3.00/5.0 |
| RF.2 | There. That is what a lake sounds like. | 15.0 | 3.35/11.7 | 2.50/8.8 | 2.74/10.2 | 3.29/11.6 | 2.96/10.8 | 2.64/4.5 | 2.50/4.0 |
| RF.3 | Someone asked us to keep them warm. They're more than fine. | 15.5 | 4.45/13.3 | 5.11/13.9 | 5.05/13.9 | 5.16/14.0 | 6.91/11.9 | 4.56/5.9 | 3.84/5.5 |
| RP.1 | There they go. All the way across. | 4.6 | 3.07/11.1 | 3.13/11.2 | 2.80/10.4 | 3.40/11.8 | 2.85/10.5 | 3.36/5.1 | 2.64/4.5 |
| RP.2 | Kelp from Tidewell, under a sky full of ice. | 4.6 | 3.62/12.2 | 3.90/12.6 | 3.84/12.5 | 4.06/12.8+ | 3.62/12.2 | 3.96/5.6 | 4.08/5.6+ |
| RP.3 | This pool won't freeze again. Something lives in it now. | 4.6 | 4.28/13.1+ | 4.45/13.3+ | 4.34/13.1+ | 4.39/13.2+ | 4.45/13.3+ | 4.20/5.7+ | 3.60/5.3+ |

**Construction.** R1 The Winter Wheel, R2 The Warm House, R3 The Ice Run.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| R1.1 | They spent years going down. Now they hold something up. | 5.8 | 4.28/13.1 | 4.94/13.8 | 4.56/13.4 | 5.38/14.1+ | 4.39/13.2 | 4.44/5.9 | 3.96/5.6 |
| R1.2 | I can see the snow through the spokes, Lumi. | 6.8 | 3.62/12.2 | 3.84/12.5 | 3.18/11.3 | 4.01/12.7 | 3.84/12.5 | 3.72/5.4 | 3.72/5.4 |
| R1.3 | Four minutes to go round. Nobody here is late for anything. | 6.8 | 4.45/13.3 | 4.28/13.1 | 4.34/13.1 | 4.45/13.3 | 4.67/13.5 | 4.08/5.6 | 3.00/5.0 |
| R1.4 | The biggest snowflake on Rime. It does not melt. I asked. | 11.3 | 4.34/13.1 | 5.05/13.9 | 4.83/13.7 | 4.39/13.2 | 4.34/13.1 | 4.80/6.0 | 4.08/5.6 |
| R2.1 | Wipe your feet, Lumi. It has a proper floor. | 7.4 | 3.62/12.2 | 4.28/13.1 | 4.23/13.0 | 4.06/12.8 | 3.68/12.2 | 4.56/5.9 | 3.48/5.2 |
| R2.2 | Outside, in the snow, in warm water. I see the point now. | 7.4 | 4.34/13.1 | 5.38/14.1 | 4.28/13.1 | 5.44/14.2 | 4.45/13.3 | 4.32/5.8 | 3.84/5.5 |
| R2.3 | I wish the drill crew could see what their hot water grows. | 8.0 | 4.45/13.3 | 5.33/14.1 | 5.44/14.2 | 6.86/11.8+ | 7.19/12.1+ | 4.44/5.9 | 4.20/5.7 |
| R3.1 | They drilled down for years. You can go down in forty seconds. | 11.3 | 4.61/13.4 | 5.60/14.3 | 5.05/13.9 | 5.05/13.9 | 4.67/13.5 | 6.12/5.1 | 3.72/5.4 |
| R3.2 | The crowd is cold, but they mean well. | 10.8 | 3.29/11.6 | 3.62/12.2 | 3.79/12.4 | 4.12/12.9 | 3.46/11.9 | 3.48/5.2 | 2.52/4.4 |

### Anvil

- **AE** is `planet/planets/anvil/engine_nine.gd` lines 1666–1704 and `nine_words.gd` → `closing`. All four holds last 5.4 seconds as the camera looks over the turntable and gardens. The lights coming on are visible. The train, kindness and search beyond the five gardens carry the scene.
- **AS** is `night_shift.gd` lines 1426–1480 with `night_words.gd` → `closing`. The first hold is 1.4 + 0.9 + 1.1 seconds. The hall gets 2.7 + 3.3. The last window gets 2.4 + two pairs of 0.4 and 0.65 + 1.7 seconds. Street, houses and hall appear in turn. Keep the soup, kitchen lamps and Saturday. The distant wink is easy to miss, so mention it even if the previous sentence goes.
- **AL** is `light_scene.gd` lines 53–89 and `light_words.gd` → `FILM`. Three remaining ring holds of 2.3 seconds in `light.json` plus 2.8 give 9.7 seconds. The next gap is 5.4 + 1.6. The white lamp is visible, but AL.2 also explains the colour change to anyone who cannot distinguish it. The telescope and “Leave it on” add a viewpoint the camera cannot show.
- **AF** at 100% is `finish_scene.gd` lines 60–81 and `finish_show.gd` lines 93–110 and 150–152. The caption starts 40.6 seconds into a 45-second film. The stacks fall quiet and the sky opens earlier. Its second sentence repeats that image. **AP** is ice from Rime. An empty pot is visible, while fresh paint on its number tells us someone plans to plant again.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| AE.1 | Look up, Lumi. The terraces. | 5.4 | 2.74/10.2 | 3.24/11.4 | 2.96/10.8 | 3.13/11.2 | 3.07/11.1 | 3.48/5.2 | 2.88/4.9 |
| AE.2 | They must have waited for the train to come in. Now they are all putting their lights on. | 5.4 | 7.24/12.2+ | 5.33/14.1+ | 6.80/11.8+ | 7.13/12.1+ | 5.33/14.1+ | 4.92/6.1+ | 3.84/5.5 |
| AE.3 | One line a night, for years. He never wrote down why. I think he didn't know it was kindness. | 5.4 | 7.46/12.3+ | 8.56/13.1+ | 7.41/12.3+ | 9.44/13.6+ | 7.79/12.6+ | 8.40/5.7+ | 6.60/5.2+ |
| AE.4 | Three hundred pots, and only five gardens here. There must be more. Let's find them. | 5.4 | 7.39/11.2+ | 7.77/11.5+ | 7.72/11.8+ | 7.94/11.3+ | 5.27/14.0+ | 7.08/5.4+ | 4.80/6.0+ |
| AS.1 | Go on, Lumi. All the way up. | 3.4 | 2.74/10.2 | 2.63/9.9 | 3.13/11.2+ | 2.69/10.1 | 3.02/10.9+ | 3.12/5.1+ | 2.88/4.9+ |
| AS.2 | The canteen street. Somebody will want soup. | 5.6 | 3.62/12.2 | 3.95/12.7 | 3.51/12.0 | 4.01/12.7 | 3.46/11.9 | 3.96/5.6 | 2.76/4.7 |
| AS.3 | The brick houses. Every kitchen had a lamp of its own. | 5.4 | 4.17/12.9 | 4.28/13.1 | 4.45/13.3 | 4.12/12.9 | 4.50/13.3 | 4.44/5.9 | 3.12/5.1 |
| AS.4 | And the dance hall. It's Saturday somewhere. | 6.0 | 3.62/12.2 | 3.68/12.2 | 3.73/12.3 | 3.46/11.9 | 3.62/12.2 | 4.32/5.8 | 3.12/5.1 |
| AS.5 | That window, far out. It has been lit all this time. Did it just blink at us? | 6.2 | 5.44/14.2 | 7.57/12.4+ | 7.11/12.0+ | 8.23/12.9+ | 7.19/12.1+ | 8.28/5.7+ | 4.68/6.0 |
| AL.1 | One from each of them. | 9.7 | 2.50/8.8 | 2.50/6.4 | 2.50/6.4 | 2.50/7.6 | 2.50/8.0 | 2.64/4.5 | 2.64/4.5 |
| AL.2 | Five colours, and together they come out white. | 7.0 | 3.79/12.4 | 3.51/12.0 | 3.13/11.2 | 3.95/12.7 | 3.40/11.8 | 3.12/5.1 | 2.88/4.9 |
| AL.3 | I can see it from the Cradle, Lumi. I don't even need the good telescope. | 6.2 | 5.22/14.0 | 5.49/14.2 | 5.38/14.1 | 5.38/14.1 | 4.45/13.3 | 6.48/5.1+ | 6.36/5.0+ |
| AL.4 | Leave it on, please. | 5.0 | 2.50/8.0 | 2.50/6.8 | 2.74/10.2 | 3.02/10.9 | 2.50/9.2 | 2.76/4.7+ | 2.50/3.2+ |
| AF.1 | The last furnace is out. The sky over Anvil clears. | 4.4 | 4.01/12.7+ | 4.34/13.1+ | 4.50/13.3+ | 4.50/13.3+ | 3.90/12.6+ | 4.08/5.6+ | 4.08/5.6+ |
| AP.1 | Cold water, on Anvil. All the way from Rime. | 4.6 | 3.62/12.2 | 3.95/12.7 | 2.96/10.8 | 3.51/12.0 | 3.29/11.6 | 4.56/5.9+ | 4.20/5.7+ |
| AP.2 | Look at the end of the row, Lumi. That pot wasn't there before. | 4.6 | 4.67/13.5+ | 4.67/13.5+ | 4.45/13.3+ | 4.67/13.5+ | 4.61/13.4+ | 4.44/5.9+ | 4.08/5.6+ |
| AP.3 | It's empty, and the paint on its number is still wet. Someone wants to plant one more. | 4.6 | 7.08/12.0+ | 7.13/12.1+ | 6.80/11.8+ | 8.01/12.7+ | 5.60/14.3+ | 6.96/5.3+ | 4.08/5.6+ |

**Construction.** A1 The Great Orrery, A2 The Hanging Gardens, A3 The Long Wire.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A1.1 | Someone wound this up and forgot to add the clock. | 5.8 | 3.95/12.7 | 4.06/12.8 | 3.84/12.5 | 4.17/12.9 | 4.01/12.7 | 4.32/5.8 | 3.12/5.1 |
| A1.2 | It is a very good sun. It is just not on. | 6.3 | 3.46/11.9 | 3.95/12.7 | 3.57/12.1 | 4.06/12.8 | 3.29/11.6 | 3.48/5.2 | 2.88/4.9 |
| A1.3 | Mind your head, Lumi. That one is an ocean. | 6.8 | 3.57/12.1 | 3.57/12.1 | 3.73/12.3 | 4.06/12.8 | 4.01/12.7 | 3.84/5.5 | 3.36/5.1 |
| A1.4 | All five in one place. I can stop using the map. | 11.3 | 3.84/12.5 | 4.34/13.1 | 4.06/12.8 | 4.34/13.1 | 3.95/12.7 | 3.84/5.5 | 3.48/5.2 |
| A2.1 | They took the roof. I call that a skylight. | 7.4 | 3.57/12.1 | 4.50/13.3 | 3.62/12.2 | 4.28/13.1 | 3.73/12.3 | 4.20/5.7 | 3.12/5.1 |
| A2.2 | That channel used to carry iron. Water is easier to stand next to. | 7.6 | 4.83/13.7 | 5.27/14.0 | 4.78/13.6 | 4.78/13.6 | 4.39/13.2 | 6.12/5.1+ | 3.96/5.6 |
| A2.3 | The fan was for the smoke. Now it just likes turning. | 8.2 | 4.12/12.9 | 4.89/13.7 | 4.78/13.6 | 5.16/14.0 | 4.50/13.3 | 6.36/5.0 | 3.48/5.2 |
| A3.1 | The brake holds, Lumi. You can enjoy the view. | 11.3 | 3.73/12.3 | 3.57/12.1 | 3.79/12.4 | 3.62/12.2 | 3.46/11.9 | 4.56/5.9 | 3.36/5.1 |
| A3.2 | Now I can see where you are. Mostly up. | 11.3 | 3.35/11.7 | 3.51/12.0 | 3.57/12.1 | 3.79/12.4 | 4.23/13.0 | 4.20/5.7 | 3.48/5.2 |

## Timed writing on screen

### Still Broadcasting

The starter television is a repeatable find, separate from the old sets that play visions. See `data/eggs.json`, `story/eggs.gd` lines 85–92 and 288–296, and `story/tv_broadcast.gd` lines 19–25, 88–98, 145–160 and 197–220. With subtitles on, the game borrows the bar and calls `show_now` at each frame boundary. Each of the 42 captions fits one page. At Normal, the 0.30-second fade in leaves at most 3.30 seconds of full contrast. **!** marks any interrupted hold. A lost fade alone does not count. The game also prints the headline on the television image after the opening static. TV.5 says a sign is visible, while the actual banner says “WE’LL BE BACK”. Give the banner time to be read.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TV.1 | OLD TOWN IN BLOOM: SEED SWAP THIS SATURDAY | 3.6 | 3.30/12.7! | 3.30/13.0! | 3.30/18.5! | 3.30/16.4! | 3.30/15.8! | 3.30/6.1! | 3.12/5.1 |
| TV.2 | MINING RIGS LAND ON EVERY WORLD | 3.6 | 2.91/10.7 | 3.18/11.3 | 3.30/13.9! | 3.30/11.8! | 3.30/14.2! | 2.64/4.5 | 2.50/4.0 |
| TV.3 | ALL FIVE WORLDS MINED OUT. THE WASTE STAYS HERE | 3.6 | 3.30/14.2! | 3.30/15.2! | 3.30/15.5! | 3.30/16.1! | 3.30/15.2! | 3.30/6.4! | 3.00/5.0 |
| TV.4 | EVACUATION: ALL RESIDENTS TO THE CRADLE | 3.6 | 3.30/11.8! | 3.24/11.4 | 3.30/12.7! | 3.30/13.9! | 3.30/13.0! | 3.30/5.2! | 3.30/5.5! |
| TV.5 | OLD TOWN, TONIGHT. A SIGN ON THE TOWN HALL | 3.6 | 3.30/12.7! | 3.30/13.3! | 3.30/16.7! | 3.30/15.5! | 3.30/14.8! | 2.88/4.9 | 2.88/4.9 |
| TV.6 | SIGNAL LOST | 3.6 | 2.50/4.4 | 2.50/6.0 | 2.50/5.2 | 2.50/4.8 | 2.50/5.2 | 2.50/1.6 | 2.50/1.6 |

The last two columns describe Normal. The three time columns give the frame duration at each setting, common to all six frames in that language. Both slower settings accommodate all six complete turns in every language.

| Language | Normal s | Longer s | Twice s | TV holds cut | Above 15 CPS |
| --- | ---: | ---: | ---: | ---: | ---: |
| English | 3.60 | 6.73 | 8.62 | 4/6 | none |
| German | 3.60 | 6.98 | 8.95 | 3/6 | 3 |
| Spanish | 3.60 | 7.88 | 10.16 | 5/6 | 1, 3, 5 |
| French | 3.60 | 7.31 | 9.39 | 5/6 | 1, 3, 5 |
| Brazilian Portuguese | 3.60 | 7.14 | 9.17 | 5/6 | 1, 3 |
| Japanese | 3.60 | 6.63 | 8.49 | 3/6 | none |
| Simplified Chinese | 3.60 | 6.09 | 7.77 | 1/6 | none |

### Sam’s photographs

These are handwritten labels. `planet/planets/ochre/moments/ochre_moment_photos.gd` lines 134–141 and 349–357 send one of six labels to `ochre_moment_photos_view.gd` lines 102–115. The text is fully visible for a 3-second hold and 5.5 seconds as the picture changes. Exclude the 1.1-second slide in and 1.4-second fade. The labels do not spend radio time.

| Cue | English | Slot s | EN | DE | ES | FR | PT-BR | JA | ZH-CN |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| OPH.1 | The silo, full to the top. | 8.5 | 8.50/3.1 | 8.50/3.2 | 8.50/3.3 | 8.50/3.1 | 8.50/2.9 | 8.50/1.8 | 8.50/0.9 |
| OPH.2 | The big wheel. We heard it all night. | 8.5 | 8.50/4.4 | 8.50/6.0 | 8.50/4.6 | 8.50/5.3 | 8.50/5.4 | 8.50/2.0 | 8.50/1.6 |
| OPH.3 | First green under the glass. | 8.5 | 8.50/3.3 | 8.50/3.5 | 8.50/3.8 | 8.50/3.5 | 8.50/3.4 | 8.50/1.4 | 8.50/1.1 |
| OPH.4 | The wind pump. It gave us tea. | 8.5 | 8.50/3.5 | 8.50/5.3 | 8.50/5.5 | 8.50/4.9 | 8.50/5.1 | 8.50/2.0 | 8.50/1.9 |
| OPH.5 | The stack, on a clear morning. | 8.5 | 8.50/3.5 | 8.50/4.1 | 8.50/4.0 | 8.50/3.8 | 8.50/3.3 | 8.50/0.9 | 8.50/0.9 |
| OPH.6 | The mast. I climbed it once. | 8.5 | 8.50/3.3 | 8.50/4.9 | 8.50/3.4 | 8.50/3.6 | 8.50/3.6 | 8.50/2.0 | 8.50/1.3 |

## Reproducing the audit

1. Match each English source to its unqualified `msgid` in the six `locale/*.po` files at this revision. All 133 keys have all six translations. Count Unicode characters, including punctuation and spaces within a page. Exclude speaker tags, discarded spaces between pages and inserted formatting. The names on the left identify cues in this report only.
2. Use `ui/subtitles.gd` lines 28–41, 336–388 and 474–577. Split after sentence punctuation, then near the middle at clause marks or spaces as `chunks` does, at 80 characters or 30 for CJK. The script checks the first 12 characters for a code point at least U+2E80. `wrap_two` balances above 42 or 16. A break inserted between CJK characters adds one character to the timer. A replaced space leaves the timed length unchanged.
3. For each page with timed length `n`, the Normal hold is `max(2.5, 1.2 + n × k, n / 15)` seconds, with `k = 0.055` or `0.12` for CJK. Sum holds across pages. Divide their combined readable character count by that sum for the printed CPS. The film maximum in the summary uses whole lines. TV cells use the shortened hold if interrupted. The TV’s own slot calculation uses `total_time` before manual line wrapping.
4. For a cue of `p` pages, add `0.60 × p` for fades and `0.45 × (p − 1)` for internal gaps. Start it at the later of its scripted cue and the previous final fade plus 0.45 seconds. Compare that final fade with the slot boundary before rounding. Reset at each film. `ui/subtitles.gd` lines 925–947, 1016–1043, 1108–1118 and 1390–1424 show the queue, the cinematic pacing exception and when a page counts as busy. `Cine.begin` hides the gameplay HUD, so these film cues do not wait for the ordinary gameplay radio limit.
5. For each **parcel**, take `last` from the destination’s `data/parcels/*.json` in `story/parcels/work.gd` lines 157–175 and 200–225. The three holds are 4.6 seconds each. Travel away can cancel the view. Each **construction** line is a separate purchase film. Take `caption` in stage order from `data/late_works.json`. Sum that stage’s `film_cams()` durations in `planet/late/<planet>/<id>_root.gd` or the `root.cams` table beside it. Subtract the first 1.2 seconds before the call in `systems/late/late_works.gd` lines 432–491. The actual call is on the first frame past that point. The 0.45-second closing fade and final wait follow the path. The longest Normal camera excess is 0.84 seconds for R2.3 in Brazilian Portuguese.
6. Keep ordinary radio separate. The 18 planetary visions call WREN after `VisionPlayer.finished` in `story/vision_tvs.gd` lines 558–606. Arrival, departure and restored notices use the story director outside the measured scenes. The fitting view, diving bell and scope have no subtitle dialogue of their own. The first launch diversion, Bloom Core memories, Cradle answer, Homecoming and the opening film lie outside the four planets’ film list.

For an engine check, start with the bar clear, record the cue calls and final `line_done` events through Engine Nine in French, Tracks in German and Lake voice in Japanese. On the TV, compare the first Spanish and third German holds in `shown_log` at Normal and Longer. Watch for a line over black as well as a lost page. The numbers above predict timing only. They cannot verify whether a player can read a particular font size over a moving scene.

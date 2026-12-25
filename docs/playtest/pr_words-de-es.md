Requested by Lucas

# German, read from beginning to end (job C1)

State: **in progress**, not READY until the tests below have run.

All 8,916 German texts were read next to the English. Most of them were good already. 179 texts are changed, all in
`locale/de.po`, and only translated lines: no English line, no order and no other language changes.

The branch is named words-de-es because the job began as German and Spanish. `locale/es.po` is not changed here:
Spanish has a helper and a branch of its own.

## What was wrong

- **Wrong or missing meaning.** One text had lost its last sentence, WREN was "she" in one place, a few lines said
  something else than the English.
- **One thing, two names.** A player could not tell that both words meant the same thing.
- **Two ways to give an order.** "Halte" and "Halt", "Wähle" and "Wähl" stood side by side. The short form was the more
  common one, so it is used everywhere now.
- **Word for word from English**, where no German speaker would say it like that.

## One name for each thing

| English | German now | was also |
|---|---|---|
| crew (robots) | Team | Crew |
| memo (the mine's) | Mitteilung | Memo |
| snowcat | Schneeraupe | Pistenraupe |
| plow blade | Räumschild | Klinge |
| haul road | Frachtstraße | Transportstraße, Transportweg |
| base | Basis | Stützpunkt |
| Waterer | Gießer | Gießbot |
| Bot Fabricator | Bot-Fabrikator | Bauroboter |
| headframe | Fördergerüst | Förderturm |
| salt pans (Tidewell) | Salinen | Salzpfannen, Salzgärten |
| office logbooks | Kontobücher | Bücher |
| lens of the camera, in the animal texts | Objektiv ("Linse" stays for lamps, and for the button "Lens" that photo mode shares with Juno) | Linse |
| harbour radio | Hafenfunk | Hafenradio, Radio |
| stack (Ochre) | Schlot | Schornstein |
| outpost | Außenposten | Posten |
| the rocket's pad on another planet | Landeplatz ("launch pad" stays Startrampe) | Startplatz, Raketenstartplatz |
| recover (a saved game) | zurückholen | wiederherstellen, the word for restoring a planet |

## The 20 worst lines

1. The crew's bench. They sent it up as men aboard. I think they were joking. Half.
   - before: Die Bank des Teams. Sie haben sie als „Leute an Bord“ hochgeschickt.
   - after: Die Bank des Teams. Sie haben sie als „Leute an Bord“ hochgeschickt. Ich glaube, das war ein Scherz. Ein halber.
2. LM-1 (and WREN, who wants it known she helped)
   - before: LM-1 (und WREN, die betonen möchte, dass sie geholfen hat)
   - after: LM-1 (und WREN, der betonen möchte, dass er geholfen hat). WREN is "er" everywhere else in German.
3. Recover (a saved game)
   - before: Wiederherstellen
   - after: Zurückholen
4. Light the Cradle Returns beacon and hear from the ark.
   - before: Entzünde das Leuchtfeuer von Cradle-Rückkehr und höre von der Arche.
   - after: Entzünde das Leuchtfeuer „Cradle-Rückkehr“ und hör, was die Arche antwortet.
5. Wait, there's someone else on the dial.
   - before: Warte, da ist noch jemand auf dem Knopf.
   - after: Warte, da ist noch jemand zu hören.
6. The founder looks very comfortable.
   - before: Der Gründer sieht sehr bequem aus. (as if he were a sofa)
   - after: Der Gründer hat es offenbar sehr bequem.
7. A moon drilled for heat until it froze.
   - before: Ein Mond, nach Wärme durchbohrt, bis er gefror.
   - after: Ein Mond, aus dem man die Wärme bohrte, bis er gefror.
8. The last valve is shut. Nothing more washes out of the cannery.
   - before: Aus der Konservenfabrik wird nichts mehr angespült.
   - after: Aus der Konservenfabrik wird nichts mehr herausgespült.
9. Tonight I tried to count them, Lumi. I lost count.
   - before: Ich habe mich verzählt. (I made a mistake)
   - after: Irgendwann kam ich nicht mehr mit.
10. Plants a paw beside every seed you sow.
    - before: Setzt neben jeden Samen, den du säst, eine Pfote.
    - after: Setzt neben jeden Samen, den du säst, einen Pfotenabdruck.
11. The free line for the player in the last school day letter
    - before: trag sie bitte ein. Gesehene Wale:
    - after: füll sie bitte aus. Wale gesehen:
12. A little robot on a pole, sure about tomorrow.
    - before: ein kleiner Roboter am Mast, der das Morgen kennt.
    - after: ein kleiner Roboter am Mast, der genau weiß, wie es morgen wird.
13. Shut the gate, the one as big as a door.
    - before: Schließ den Schieber, den so groß wie eine Tür.
    - after: Schließ den Schieber, der so groß wie eine Tür ist.
14. Your builder is ready. Start it at the Bot Bay.
    - before: Dein Bauroboter ist bereit.
    - after: Dein Bot-Fabrikator ist bereit.
15. It lies under the trash at Cinder Gate. (one of Edwin's things)
    - before: Es liegt unter dem Müll am Schlackentor.
    - after: Sie liegt unter dem Müll am Schlackentor.
16. It comes from under the water.
    - before: es kommt von unter dem Wasser.
    - after: es kommt von unten aus dem Wasser.
17. The Upturned Hull
    - before: Der Kieloben-Rumpf
    - after: Der umgedrehte Rumpf
18. The Ice Run
    - before: Die Eisbahn (a skating rink)
    - after: Die Bobbahn
19. The Night Dress
    - before: Das Nachtkleid
    - after: Der Nachtschmuck
20. SKYWAY OPEN ALL ABOARD
    - before: SKYWAY OFFEN ALLE EINSTEIGEN
    - after: HOCHBAHN OFFEN ALLE EINSTEIGEN

## How it was tested

- A small script (not committed) read the whole file before and after: 8,916 entries, the same English lines in the same
  order, no empty entry, no broken placeholder, tag or line break. 163 entries are the same as in English; they are names,
  units and signs.
- A search of `tests/*.gd` found none of the old German lines.
- Reviewed by a second helper, by reading only. It found three more lines with old words and ten places without the
  no-break space; they are repaired.
- The game's own tests: not run yet.

## UNTESTED

- No native speaker has read the German.
- Nobody has looked at the changed texts on the screen. The ones that grew and stand in a small place are
  "Außenposten reparieren", "geh zur Markierung „Hilfe“" and "Halt vorwärts gedrückt, um zu fahren".

🤖 Generated with [Claude Code](https://claude.com/claude-code)

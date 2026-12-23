# The card's beam for four kinds of step on later planets (story/objectives.gd, `step_target`)

`climb_card_beam.patch`, written against team/lead (c93c7528). An earlier copy of the same change ran inside the pacing runs with no script error; what the beam shows on screen is UNTESTED. Verdance steps have their own targets by id; a
later planet's `tower`, `bench` and `build` steps, and stat steps on `contracts_done`, fall through to
"hex": the beam stands on a dirty hex while the card asks for something at the workbench. The card's
words do name the workbench and the tab, so nobody is stuck, but the beam points the wrong way.

With the patch: `tower` -> the signal tower's row, `bench` -> the bench tier's row, `build` -> that
machine's row in the Build tab, `contracts_done` -> the Requests tab when one is ready to claim (else
the trash, since requests are filled by cleaning), and `research_done` / `contracts_done` with a
`needs_bench` the bench lacks -> the bench tier's row. `_earn_first` still sends the beam to the trash
while the price is out of reach.

Rime's steps that gain from it: `tower`, `rime_requests`, `rime_research3`, `rime_telescope`,
`rime_tower4`.

Apply: `git apply planet/planets/rime/shared_requests/climb_card_beam.patch`

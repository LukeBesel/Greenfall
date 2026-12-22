# Handoff: F196 to F200 (bridge and district sequence)

Branch `fable/verdance-F196-4f5366d`, base 4f5366d. New files only, no PR, never merged.

- F196 (4 tests, 63 asserts) and F197 (2 tests, 134 asserts): done here, no defect, nothing to wire.
- F198, F199, F200: done by another worker on `fable/verdance-F197-a01aff73`, no defect reported.
  Their stated limits: F198 is a dry-land upper bound, F199 did not drive a real sled, F200 used
  synthetic banks.
- Reusable: `tools/fable/f196/bank_walk.gd` (real game, real saves, fixed bank cleanup) and
  `tools/fable/f197/repair_race.gd` (Lumi at the controls, crew finish, press, ledger).

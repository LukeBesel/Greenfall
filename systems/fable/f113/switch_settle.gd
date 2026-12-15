extends RefCounted
## F113 · Settle a far crew's work account when its robot becomes visible mid-hex.
##
## Far work is an account (SphereCrew._left: the fraction the crew says is left); the laid-out
## pieces follow it "a piece ahead or behind". When the robot is promoted beside Lumi,
## SphereCrew._work_pieces drops the account and the pieces become the truth. Whatever the pieces
## were ahead by was removed from the hex but never reached the hopper.
##
## owed_units() is that difference in units, read without changing anything. Isolated: the game
## does not call this. docs/fable/F113.md has the proposed diff.

## Units already gone from hex `c` as pieces but not yet credited to any hopper (0 when the
## account and the pieces agree, or when the pieces are behind).
static func owed_units(crew: SphereCrew, c: int) -> float:
	if not crew._left.has(c):
		return 0.0
	var account: float = crew.junk_left(c)
	var real: float = crew._real_left(c)
	return maxf(0.0, account - real) * crew.units_per(c)


## Units the account has credited that are still lying as pieces (the pieces are behind): the
## robot would be paid for them twice if the account were simply dropped.
static func overpaid_units(crew: SphereCrew, c: int) -> float:
	if not crew._left.has(c):
		return 0.0
	return maxf(0.0, crew._real_left(c) - crew.junk_left(c)) * crew.units_per(c)

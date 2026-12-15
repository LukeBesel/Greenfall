# GUT reports three failed writes in the two deliberate I/O failure tests.
# Accept each only when GUT also saw the expected error in the same test.
function finish_test() {
	if (errors != asserted || errors > allowance) bad = 1
	errors = asserted = allowance = 0
}
/^res:\/\/tests\/test_/ { finish_test(); suite=$0 }
/^\* test_/ {
	finish_test()
	if (suite == "res://tests/test_campaign_parts.gd") {
		if ($2 == "test_failed_drive_writes_refund_exactly_and_never_grant_the_tier") allowance=2
		if ($2 == "test_reset_write_failure_keeps_the_previous_worlds_and_success_replaces_the_backup") allowance=1
	}
}
/^ERROR: Could not open save for writing: user:\/\/saves_test_campaign_parts_[0-9]+_[0-9]+_round\/p1\/(profile|slot_0)\.save\.tmp$/ { errors++; next }
/\[ExpectedError\].*Expected push_error error containing .*Could not open save for writing/ { asserted++ }
/(^|[[:space:]])(SCRIPT ERROR|SHADER ERROR|ERROR):|\[GUT ERROR\]/ { bad = 1 }
END { finish_test(); exit bad }

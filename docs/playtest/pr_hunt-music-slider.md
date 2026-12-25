Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Settings: Music on the first page moves the songs too

**What was wrong**
Since the songs have a slider of their own ("CD songs"), Music moved only the built-in score. The first page of the settings shows Music alone: at 0% the song on the title played on just as loud, and so did the opening film's song. The slider that works stands far down on the Sound page, behind More settings. On that page the words under Music, "The songs while you play and in films", were about the other slider. Found by reading the code.

**What changed**
- `ui/settings_panel.gd`: on the first page Music sets both levels. On the Sound page the two stay apart, and the line about the songs now stands under CD songs (`ui/access_rows.gd`).
- `autoload/Settings.gd`: Reset on the first page brings both back.
- Who has set the two apart on the Sound page loses that when moving Music on the first page.
- No new words. Old settings files load as before.

**How it was tested**
Not run yet: one new test in `tests/test_access_audio.gd`.

**UNTESTED**
- How the two pages look with the line moved.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

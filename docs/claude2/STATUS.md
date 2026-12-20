# Claude 2 status (coordinator: Claude 2 cloud session, Opus 5.5)

Pinned base: 6762a03497ed4ea6f291029ba11f03225b569f63 (Godot 4.7.2-stable official, linux x86_64, headless, 4 cores / 15 GB, no GPU).
Brief: origin/codex/opus-brief-6762a034 @ 0eff3916. No docs/CLAUDE2_REPLY.md yet.
Both lanes run from one coordinator, so this file aggregates Fable and Opus. Godot processes are capped at 3 concurrent (flock wrapper).

## 2026-12-20 05:40 UTC | launch
- Fable 5.2 lane: blocks C201, C206, C211, C216, C221, C226, C231, C236, C241, C246, C251, C256 (one worker each, branches claude2/CNNN-6762a034).
- Opus 5.5 lane: blocks C261, C266, C271, C276, C281, C286, C291, C296, C301, C306, C311, C316 (one worker each).
- All 24 groups launched at once (12 per lane). Each worker claims docs/claude2/CNNN.md on its branch before coding.
- Blockers: none yet. Next: hourly entry with per-block SHA and evidence.

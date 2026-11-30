## 1. Build
- [x] 1.1 voice-collect reads voice frames, voice segments and typed turns in ordinal order, with ordinals per turn and counts per source
- [x] 1.2 Loud failures (exit 5): broken line, unknown realtime type, frame channel, role or delegation source, handed text not in the owner's voice lines; exit 4 names the reason
- [x] 1.3 Synthetic fixtures and tests: frames, segments, a mixed file, an unknown channel (must fail), a word lost from the frames (must fail), an agent's thread (exit 4), `--latest` on frames
- [x] 1.3a zstd-compressed rollouts (stdlib or the zstd command), a word split across segments, a binary file (exit 2)
- [x] 1.4 Orchestrate section 9: the agent check in chunks and the collect step on a checked transcript
- [x] 1.4a Orchestrate section 9: the interviewer's answer check and the final coverage check in every prompt (HOME-494)
- [x] 1.5 Real check: the two 30.11 rollouts against the transcript a home wrote by hand (74 frames, 31 of the owner, and the typed turn match; the research thread exits 4), and two agent checks of the 30.11 rollout (the first parsed the file its own way, so the skill now asks for the chunks and their ranges)

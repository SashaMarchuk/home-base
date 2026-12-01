## Why
An owner request from 30.11. `scripts/voice-collect` returned "no transcript segment" (exit 4) on a real voice interview, so the answers were collected by hand. The owner asked for a reliable voice-collect, for answers checked by an agent and not only by a script, and for the check to read the raw data in pieces so that no detail is lost.

Facts used (checked on eight real Codex voice rollouts, 23.11 to 30.11, Codex Desktop 0.171):
- Since 23.11 every voice line is a `realtime_item` line whose payload has `"type": "frame"` and `channels.voice_transcript` = `{"role": "user" | "assistant", "text": ...}`. The format voice-collect read, `transcript_segment`, is in a 19.11 rollout. Codex compresses older rollouts (`rollout-*.jsonl.zst`, zstd): the 19.11 one is compressed, and voice-collect stopped on it with a UnicodeDecodeError. In segments a word may be split across two lines; a delegation then writes it with a space ("grill ing"). Other `realtime_item` payload types seen: `realtime_session_started`, `realtime_session_closed`, `bem_item_promoted` (no words).
- Text the owner typed is an `event_msg` line `item_completed` whose item is a `UserMessage` with a `client_id`. The first one is the interview prompt. The same text is also a `response_item` user message, next to the instruction blocks, so only the `item_completed` copy is read.
- The voice layer hands the text agent a `UserMessage` wrapped in `<realtime_delegation>`: an `<input>` (the owner's last words, cut with "…" after about 2,000 characters, HTML-escaped) and a `<transcript_delta>` (`user:` and `assistant:` lines). A wrapper with `<source>transcript_tail_flush</source>` comes when the voice chat ends. On the eight rollouts, every handed text but one two-letter fragment is in the owner's frames.
- A thread that an interviewer starts for research (`thread_source` `agent_created_thread`) holds no owner text.
- Frame ordinals and `observed_at_ms` give the same order; no frame id repeats.
- A collector that read the 23.11 rollout by hand lost 29 of the 122 owner voice lines (an audit of 30.11).

## What Changes
- HOME-450 changes: voice-collect reads plain and zstd-compressed rollouts (Python's `compression.zstd`, 3.14+, or the `zstd` command), and voice frames, voice segments and typed turns, in ordinal order, shows each turn's ordinals, and counts the owner's and the interviewer's lines per source.
- New HOME-492: voice-collect fails loudly. A line that is not JSON (except an unfinished last line), an unknown realtime item type, frame channel, voice role or delegation source, and a handed text not found in the owner's voice lines make it exit 5; the transcript is still written and lists them at its end. Exit 4 says why there is no owner text.
- New HOME-495 (an owner decision of 30.11 in a home, taken into the base): every interview prompt tells the interviewer to ask one decision per turn, give each spoken item its own context, say which item and option each answer maps to (asking when unsure), and end with a check that every item got an answer. In the 30.11 interview the owner twice had to ask whether his words answered the question.
- New HOME-493: an agent checks every transcript against the raw rollout, in chunks of at most 50 lines, every line read (a `jq` view that cuts only long texts and marks the cut), before any answer is matched. The orchestrate skill (section 9) describes the check and the collect step reads only a checked transcript.

## Impact
- `scripts/voice-collect`, `scripts/tests/run.sh` (group `voice`), new synthetic fixtures `voice-frames.jsonl`, `voice-mixed.jsonl`, `voice-unknown.jsonl`, `voice-agent-thread.jsonl`; the fixture `voice-rollout.jsonl` loses its broken line (a broken line now fails loudly and has its own test).
- Orchestrate skill, section 9. The transcript format changes: `**[hh:mm:ss] Me** #n: text` instead of `**[hh:mm:ss] Me:** text`, and the header gains the counts.
- No new dependency (`jq` is used only by the agent check, as a reading aid).

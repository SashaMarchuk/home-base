## MODIFIED Requirements

### Requirement: HOME-450 A voice transcript from the rollout
`scripts/voice-collect` SHALL read a plain or a zstd-compressed (`.jsonl.zst`) Codex rollout, and in it the voice lines (`realtime_item` lines of type `frame` with the channel `voice_transcript`, and of type `transcript_segment`) and the owner's typed turns (`item_completed` `UserMessage` items without a `<realtime_delegation>` wrapper), in their ordinal order. It SHALL print one timestamped turn, with its ordinals, per run of neighbouring voice lines of one speaker and one source, joined as written, and one turn per typed text; labelled "Me" for the user and "AI" for the assistant, text verbatim; the opening prompt (a typed text before any voice line) only by its first line and its length. It SHALL drop only an AI voice line that is only a backchannel (a default English list, replaced by `voice.backchannels` when set), and SHALL count the owner's and the interviewer's lines per source in the header and on standard error.

#### Scenario: A backchannel and a short answer
- **WHEN** the AI says only "Mm-hm." and the user says only "Yes."
- **THEN** the AI line is dropped and the user's "Yes." is kept as a turn

#### Scenario: A home's own backchannels
- **WHEN** `voice.backchannels=si,da` is set and the AI says only "Si." and later only "Mm-hm."
- **THEN** the "Si." line is dropped and the "Mm-hm." line is kept

#### Scenario: A word split across segments
- **WHEN** two neighbouring AI segments split one word
- **THEN** the turn holds the word whole

#### Scenario: Voice frames and a typed turn
- **WHEN** a rollout holds an opening prompt, voice frames of both speakers and a text the owner typed after the voice chat
- **THEN** the transcript shows the prompt's first line, every frame in ordinal order and the typed text as "Me (typed)", and the header counts each source

#### Scenario: A compressed rollout
- **WHEN** the rollout is `rollout-*.jsonl.zst`
- **THEN** the transcript is the same as for the unpacked file, and a file that is neither UTF-8 text nor zstd exits 2 and says so

#### Scenario: The newest voice chat
- **WHEN** it runs with `--latest --since <time>`
- **THEN** it reads the newest rollout under the Codex sessions folder that holds a voice line at or after that time, plain or `.zst`, and exits 4 when none does

## ADDED Requirements

### Requirement: HOME-492 voice-collect fails loudly
`scripts/voice-collect` SHALL never skip in silence a line that may hold the owner's words. It SHALL exit 5, still writing the transcript and listing each case at its end and on standard error, when a line other than an unfinished last line is not JSON, when a `realtime_item` type, a frame channel, a voice role or a delegation source is one it does not know, and when a text the voice layer handed the text agent (a delegation's `<input>` or a `user:` line of its `<transcript_delta>`) is not found, word by word in order, in the owner's voice lines near it. It SHALL exit 4 with the reason when a rollout holds no owner text.

#### Scenario: An unknown channel
- **WHEN** a frame holds a channel other than `voice_transcript`
- **THEN** it exits 5 and the transcript ends with that line's ordinal and the channel's name

#### Scenario: Owner text only in a delegation
- **WHEN** a delegation's `<input>` holds a word that no owner frame near it holds
- **THEN** it exits 5 and the transcript ends with the full handed text

#### Scenario: A thread opened by an agent
- **WHEN** a rollout has no voice line and no typed turn and its thread was opened by an agent
- **THEN** it exits 4 and says so

### Requirement: HOME-493 An agent checks every voice transcript
Before any answer is matched to a question, an agent with a fresh context SHALL read the whole raw rollout in chunks of at most 50 lines, every line and not a view filtered by type nor a parse of its own, SHALL list each chunk's line range with the owner lines found in it, and SHALL report the owner lines it confirmed in the transcript, any owner line missing from it, any line it holds that the rollout does not, and the lines it could not classify; its counts SHALL equal the transcript header's. A missing line SHALL be added from the raw rollout with its source and ordinal, an added line removed, and the collect step SHALL read only a transcript that passed this check.

#### Scenario: A line the script missed
- **WHEN** the agent finds an owner text in the rollout that the transcript does not hold
- **THEN** the line is added with its ordinal and source before the answers are written, and the check's counts are named in the answers file

### Requirement: HOME-494 The interviewer confirms each answer and checks coverage
Every interview prompt SHALL tell the interviewer to ask one decision per turn, to give every spoken item its own short context, to say after each answer which item and which option it answers and ask the owner to confirm when unsure, and to end with a check that every item got an answer, naming each item that did not.

#### Scenario: The owner talks about something else
- **WHEN** the owner's words after a question do not clearly answer it
- **THEN** the interviewer names the item and the options and asks before it records an answer

#### Scenario: The end of the interview
- **WHEN** the last item has been asked
- **THEN** the interviewer lists the items without an answer, or says that every item got one

# LLMNotch

`LLMNotch` is a macOS notch-style utility that watches local Claude Code and Codex session stores and surfaces when one or more sessions are waiting for human input.

It handles multiple Claude sessions, Claude subagents, Codex threads, and Codex worker/default agents by aggregating all ready items into one floating top-center panel.

## Detection rules

- Claude Code: a session is treated as ready when its latest assistant turn ends with `stop_reason: "end_turn"` and there is no newer user turn.
- Codex: a thread is treated as ready when its rollout log has a terminal `task_complete` event and there is no newer active turn after that.

## Run

```bash
swift run LLMNotch
```

Open the package in Xcode if you want to sign, archive, or turn it into a normal `.app` bundle.

## Notes

- The app reads `~/.claude/projects` and `~/.codex/state_5.sqlite`.
- It also reads Codex rollout JSONL paths recorded in the SQLite thread table.
- Only recent files and threads are scanned to keep polling lightweight.
# fk-3

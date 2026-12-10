---
name: pi-delegate
description: |
  Delegate and oversee Pi agents in tmux or Rex.
  Triggers: "🧵", "thread", "delegate", "orchestrate", "oversee", "worktree", "wt", "spawn", "FAF", "🔥".
  Use for launching, monitoring, following up with, or coordinating delegated Pi work.
---

# pi-delegate

`pi-delegate` launches a child Pi in a tmux window or Rex tab, reports its Pi session ID and backend IDs, then returns. Delegation stays supervised without blocking the parent: the `pi-ipc` extension notifies the parent after every child `agent_settled` event.

## Launch the delegate

`pi-delegate` only accepts prompt files: use an existing issue, plan, design, or spec, or write generated prompt text to a temporary file first. Child prompts must contain only the delegated work. Do not forward parent-only orchestration such as "in a thread," subsequent tasks, cleanup, or supervision; the parent owns follow-on work.

Choose a human-readable `--task-slug`: lowercase letters, numbers, and internal hyphens, at most 13 characters.

```bash
pi-delegate \
  --task-slug 'auth-research' \
  --prompt-file '<prompt-file>'
```

This launches in the current tmux or Rex session and working directory. Add flags as needed:

- `--target '<repo-or-worktree>'`: launch in an existing workspace for that checkout. In Rex, the workspace must have the name assigned by `worktree-open` or `wtb`.
- `--worktree '<branch>' --model "openai/gpt-6.2-sol" --thinking "high"`: create a new worktree and workspace without switching to it. Worktree delegates always use the `strong` profile. `pi-delegate` pulls local `main` first and branches from its updated HEAD; add `--source-ref '<ref>'` only to start from an explicit ref.
- `--no-callback`: fire-and-forget. The child stays in its tmux window or Rex tab, but do not wait for, supervise, or expect a notification from it.
- `--block-nested`: the child must not use supervised delegation; fire-and-forget delegation remains allowed. Delegated Pis may otherwise delegate distinct, self-contained subtasks.
- `--pi-session`, `--model`, `--thinking`: when supplied by the request.
- `--skill --block-nested`: used by skill metadata delegates when `pi.allowChildDelegation` is `false`.

Request shorthands:

- `wt` means `--worktree`. Ask whether callbacks should be enabled unless the request already specifies normal supervision, no callback, `FAF`, or `🔥`.
- `FAF` and `🔥` mean `--no-callback`.

`pi-delegate` applies this machine's delegate speed. Pass `--speed off|fast|flex|ultrafast` only when the user asks for a speed. It never changes the model or thinking level.

Confirm the launcher prints `launched`; if slow worktree setup moves the command to the background, wait only for its automatic completion notification. Keep the task, child Pi session ID, and window for supervision when callbacks are enabled.

After launch, end the current turn with a brief delegation-in-progress status; do not claim the task is complete. Do not poll while waiting: no `capture-pane`, `rex capture`, `bash_process`, `sleep`, or repeated status commands. Inspect the pane only if the notification is incomplete or the user explicitly requests live monitoring.

## Oversee delegated work

Use `pi-jq` to read Pi session.jsonl files.

When `pi-ipc` delivers a `pi-ipc.delegate-settled` notification, use the delegated status embedded in the notification as the primary report. Do not run `pi-jq` again unless the embedded status is incomplete, reports an inspection failure, or richer diagnostics are necessary. Inspect the terminal only if session inspection fails or terminal-only state is required. Do not present the task as complete while notified work remains unresolved.

If the task remains unresolved, send follow-up instructions with `pi-ipc-send` using the child Pi session ID recorded at launch. The child will notify the parent again when the follow-up turn settles; assess the fresh embedded status directly before deciding whether more work is needed.

Write multiline follow-up messages to a file under `/tmp` with the write tool, then pipe it to the sender:

```bash
pi-ipc-send '<child-session-id>' --after-turn < /tmp/pi-followup-<task>.md
```

`--after-turn` delivers immediately when the child is idle and otherwise steers after its current assistant turn and tools. Use `--follow-up` only when the message must wait for the entire active agent run. Send the file contents, not an `@file` reference. If delivery is unavailable, report the failure instead of falling back to terminal input; send terminal input only when the user explicitly asks for it.

For skill delegates, close only the reported child window after confirming the task is resolved:

```bash
# tmux
tmux kill-window -t '<window-id>'

# Rex
rex --autostart=false window close -s '<session-id>' '<window-id>'
```

Worktree delegates are the exception: leave their windows open after completion for human follow-ups. Do not close a worktree delegate's window unless the user explicitly asks.

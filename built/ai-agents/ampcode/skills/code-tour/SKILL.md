---
name: code-tour
description: Create and launch a temporary JSON-driven code tour in the user's running Neovim, with highlighted ranges, contextual buffer annotations, and an indented location list. Use when asked for a code tour or a guided walkthrough of code in Neovim.
---

# Code tour

Trace the requested behavior, generate a JSON tour, and open it in the correct running Neovim through `custom.code-tour`. Do not change source contents, save buffers, install plugins, or restart the editor unless requested. The renderer creates a dedicated temporary tab and preserves the original workspace.

## Prepare the tour

1. Find the main Neovim in the intended Rex or tmux workspace. Confirm the editor's working directory before resolving filenames.
2. Read the relevant code and trace the behavior from the caller's perspective. Use live buffer contents when unsaved edits may differ from disk.
3. Write `overlay/branch/<topic>-tour.json` in the repository. Use the schema below, with current line numbers.
4. Launch synchronously through `--remote-expr`. Validation errors return a nonzero exit before changing an active tour. Correct the JSON rather than bypassing validation.
5. Confirm the location list and annotations are visible. Report the JSON path and remind the user of navigation and cleanup.

## JSON format

```json
{
  "title": "Starting Handy with Niri",
  "entries": [
    {
      "filename": "flake/modules/home-manager/nixos/graphical/niri/config.kdl",
      "line": 95,
      "location_list_text": "Start Handy when Niri starts",
      "buffer_annotation": "Handy is ready for dictation without opening a window at login"
    },
    {
      "filename": "flake/modules/home-manager/dot-files/Scripts/nixos/launch-in-app-scope",
      "line": 20,
      "end_line": 25,
      "location_list_text": "  Launch Handy in an app scope when the Wayland session manager is active",
      "buffer_annotation": "Without an active session manager, launch directly in a separate session"
    }
  ]
}
```

| Field | Meaning |
|---|---|
| `title` | Required string, used as the location-list title. |
| `entries` | Required nonempty array, ordered as the reader should follow the code. |
| `filename` | Required file path, relative to the original Neovim window's working directory or absolute. |
| `line` | Required positive, 1-based starting line and jump target. The cursor lands on its first nonblank character. |
| `end_line` | Optional inclusive highlight end, at least `line`; defaults to `line`. |
| `location_list_text` | Required location-list description. Leading spaces are preserved verbatim. |
| `buffer_annotation` | Optional short, single-line virtual text beside the starting line. Omit it when it adds no useful context; the range still gets highlighted and listed. |

Do not add other fields, step numbers, anchors, explicit depths, or nested children. The example's line numbers are illustrative: verify them against the current source before using it.

## Shape the walkthrough

- Start at a user-facing entry point, then follow meaningful calls, branches, state transitions, and side effects. Separate setup and parallel status paths from actual nested calls.
- Indent `location_list_text` by two spaces per call depth when entering a callee. Dedent when returning to a sibling or the caller. Keep the array flat; indentation is presentation, not a generated call graph.
- Prefer repo-relative filenames. The renderer appends `basename:line` to each list row, so do not repeat the path there. Mention the subsystem or directory in the description when basenames would be ambiguous.
- Prefer fewer important, cohesive ranges: a function, branch, or meaningful block. Do not turn every statement in one file into a separate entry. Add a callee entry only when seeing its implementation explains something important.
- Use `location_list_text` to orient the reader: what role does this range play in the larger flow? Use `buffer_annotation` to reveal intent, an invariant, a tradeoff, a surprising consequence, or an external boundary.
- Avoid annotations that merely translate syntax, such as `pass --start-hidden`. Prefer context, such as `Handy is ready for dictation without opening a window at login`. Ground claims in the code; do not invent motivation or repeat the list description.
- Keep annotations brief and insightful. Omit low-value annotations rather than filling every range with text. Do not add synthetic numbered labels or a repetitive `Tour:` prefix.

## Find the editor and launch

### Rex

Run on the server that hosts the requested workspace. Use `rex session ls --json` to find its session ID; omit `--session` only when the current Rex workspace is the intended target. `rex-nvim rpc` targets the main editor started by `v` without starting another editor or switching Rex tabs. If no main editor is running, ask the user to start it with `v .` in their editor tab.

```sh
rex-nvim rpc --session "$SESSION" 'getcwd()'
rex-nvim rpc --session "$SESSION" \
  "luaeval(\"require('custom.code-tour').open(_A)\", '/absolute/path/to/overlay/branch/example-tour.json')"
```

### tmux

The main Neovim in a tmux session normally owns the session's `NVIM_SOCKET`. Use the requested session; do not assume the agent's session is the target.

```sh
# Example target: nix-private, editor in window 1.
SESSION=nix-private
SOCKET=$(tmux show-environment -t "$SESSION" NVIM_SOCKET | cut -d= -f2-)
test -S "$SOCKET"

# Confirm this is the intended repository/editor.
nvim --server "$SOCKET" --remote-expr 'getcwd()'

# The JSON path resolves against Neovim's current working directory.
nvim --server "$SOCKET" --remote-expr \
  "luaeval(\"require('custom.code-tour').open('overlay/branch/example-tour.json')\")"
```

For the current tmux session, obtain its name with `tmux display-message -p '#{session_name}'`. An absolute JSON path avoids ambiguity if the editor's working directory differs from the shell's. Use safe quoting for paths; do not interpolate unescaped arbitrary strings into Lua expressions.

If `NVIM_SOCKET` is absent or stale, inspect the requested editor pane and match its process ancestry to a Neovim `--listen` socket. Do not use the first Neovim process you find:

```sh
tmux list-panes -t "$SESSION:1" -F '#{pane_pid} #{pane_current_command}'
ps -eo pid,ppid,args | rg '[n]vim.*--listen'
```

A successful launch returns the entry count. Opening a valid new tour replaces the active one rather than accumulating tabs. Invalid JSON leaves the existing tour untouched. External-file-change recovery is out of scope; regenerate a tour when its coordinates become stale.

## Navigate and stop

Inside the tour tab, in normal mode:

- `l` / `L`: next / previous entry, wrapping without an explicit count.
- `]l` / `[l`: the underlying location-list navigation, also available outside tours. Count-prefixed navigation keeps native behavior and does not wrap.
- `[L` / `]L`: first / last entry.
- Enter on a location-list row: jump to that entry.
- `q` or `:CodeTourClear`: remove annotations, close the temporary tab, and return to the original workspace. Prior global mappings are restored when leaving the tour tab; buffer-local mappings are left untouched.
- `:lclose` / `:lopen`: hide / reopen only the location-list window, without stopping the tour.

Stop programmatically:

```sh
# Rex
rex-nvim rpc --session "$SESSION" "luaeval(\"require('custom.code-tour').clear()\")"

# tmux
nvim --server "$SOCKET" --remote-expr \
  "luaeval(\"require('custom.code-tour').clear()\")"
```

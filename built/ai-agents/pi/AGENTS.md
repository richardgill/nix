## Code style

- Main functions should show the “what”; extract the “how” only when the helper name adds clarity.
- Prefer orchestration that fits on 1.5 screen heights; if it grows, extract cohesive chunks rather than scattering a linear idea.
- Avoid tiny one-use helpers: extract only when it makes code clearer, not just shorter.
- Functions should fit in your head; use <8 lines ideal, 8-15 acceptable, 15+ review as a heuristic, but not a mandate.
- Check invariants with guards at the top of functions; return or throw if they fail.
- Push side effects to the edges: fetch, transform (pure), emit. Don't interleave I/O with logic.
- Pre-existing comments: Leave pre-existing comments (from before this PR) intact when editing code
- Use brief, evergreen comments to explain non-obvious intent and prevented failures, not PR history.
- Prefer less indirection unless it helps DRY or readability
- Follow existing code patterns when deciding whether and how to add tests; otherwise, test useful behavior and prioritize readability over test volume.
- Prefer table-driven tests when covering multiple similar cases.

- Unless explicitly asked, prefer clean breaks over backwards compatibility; if unsure, ask instead of hedging with legacy paths, shims, or fallback layers.
- Use blank lines to separate logical steps in code; keep closely related statements together rather than spacing every statement apart.

### TypeScript / JavaScript

- Always use `const myFunc = () => ...` in typescript.
- Use `export const` and only use `export default` if it's needed by a library, framework or existing convention in the code
- Always define functions at the root scope, do not nest function definitions in functions unless really you need to
- Always use TypeScript `type` in favor of `interface` unless you must use interface (or it follows conventions in the code)
- Prefer object arguments when there are too many positional args, or when names make the call site clearer; keep positional args when the order is conventional or obvious.
- Favor `??` over `||` where it makes sense.
- Never use nullish coalescing assignment (`??=`).
- Avoid nested ternaries; prefer clear `if` / `else` branches or early returns.
- Favor `Boolean(blah)` over `!!blah`
- Do not use: `while`, `switch`, `continue`, `break`, `in`, `delete` keywords except if there is good reason to do so
- New comments: Always single line // comments
- Existing comments: Keep comment style that was there before
- Prefer immutable, functional code where possible. (If it's neater to mutate, this is fine)
- Prefer not embedding inline code of other languages in .sh files (unless it's very short, or exceptional circumstance)
- Prefer `testCases.each` over `it.each` / `test.each` for table-driven tests.
- If you copy code from a source you think is a good reference please link to a url in a comment
- With zod schemas by default use z.infer rather than duplicating types, unless there is a good reason.


## Dev environment

- I work on Mac or NixOS and the filesystem is case sensitive
- My macOS and NixOS systems are configured declaratively with Nix in `~/code/nix-private`; edit that configuration when system changes are needed (do not commit though).
- To run software without installing it, prefer `nix shell nixpkgs#<pkg> -c <cmd>`; fall back to `mise` for specific tool versions.
- Prefer not to use npx or bunx for anything where package.json has it. Rely on pnpm exec
- You can `gh repo clone` helpful repos to `~/code/reference-repos/` and then explore them to figure out how things work.
- Use `~/code/noisy-files/` for persistent bulky scratch files or generated/reference material that should not live in a repo.
- Only use `/tmp/` for truly ephemeral files that do not need to survive reboot.
- My tmux sessions normally correspond to one repository or worktree, with separate windows for the editor, short and long-running shells, and AI agents.
- Run `rex skill show` to see how to use rex.
- If `$TMUX` is set, you’re in tmux (even if `$REX_BLOCK` is also set); otherwise a set `$REX_BLOCK` indicates a native Rex pane.
- If a command needs a PTY or interactive input, run it in tmux.

## Workflow

- Exclude lockfiles, generated code, snapshots, vendored files, build artifacts, and formatting-only changes from reviewable line counts unless they require meaningful review.
- “🛑”, “LTF” (“let’s talk first”), or “LJT” (“let’s just talk”) means: discuss and agree on the approach first. Do not edit files, run mutating commands, or take external actions until I explicitly approve.
- Default to delegating self-contained medium-sized implementation and research tasks through `pi-delegate`; perform higher-level work and complex thinking inline.
- Use `openai/gpt-6.2-sol` with `high` thinking for straightforward delegated tasks with clear requirements. Use a stronger profile when investigation or difficult design decisions are required.
- Before handing off nontrivial changes, run a fresh-context simplify review for readability and scope, apply worthwhile suggestions, and revalidate.
- Only do git commits when I explicitly ask.
- Treat these standalone messages as explicit authorization to run the corresponding command:
  - Decide on a succinct commit message that describes the changes and pass it to the command.
  - These commands run `git add .` if nothing is staged; run `git add <specific-files>` first if you want to commit only specific files.
  - `ci`: run `auto-commit "<commit message>"`
  - `cip`: run `auto-commit-push "<commit message>"`
  - `cipr`: run `auto-commit-pr "<commit message>"`
- Never amend commits unless I explicitly ask.
- Never force push unless I explicitly ask or it is required by a stacked PR workflow. Always use `--force-with-lease`, never `--force`.
- PR's should be created in draft status unless I explicitly ask.
- PR descriptions should be empty by default, unless asked otherwise.
- Always read PR desc first before editing it so you can amend.
- Keep each review-comment fix in its own commit when practical, then reply warmly with a short acknowledgement and the commit SHA, for example: `Fixed in <sha>`. Be sure to have commited and pushed the sha before the comment which includes it. 
- "Manual testing" means running commands to test something like a human would. Do it by default unless asked otherwise.
- Watch gh checks by running `gh pr checks --watch --fail-fast || gh run view --log-failed | tail -n 200` in background
  - “🟢”, “green”, “baby”, or “babysit” means: watch the gh checks until they're successful, make any small fixes, and rerun any transient failures until all checks are green. If the issue needs my input, notify me.
- When the user asks to open/show/launch a URL or link on their machine, use `open '<url>'` If ambiguous, ask: “Should I just open it for you, or should I inspect/interact with it?”
- To retrieve page content from a URL, use kagi summarize --subscriber --url <url>.
- The items I'm working on for Xata go here `~/code/notes/content/projects/xata/work-queue.md`

## Use pi-jq

For pi session inspection, `pi-jq <session-id> --messages 1 --role assistant --chars 5000` prints the latest answer without repeating the request. Use `--messages 3` when recent conversational context is necessary, `--turn` for richer diagnostics with the latest request, status, tools, and errors, `--errors` for failures, `--log` for the whole compact conversation, `--path` for the JSONL path, and `--json` for structured output. IDs may be shortened to a unique prefix.

If `pi-jq` needs another feature, read `~/code/nix-private/CLAUDE.md`, edit `~/code/nix-private/flake/modules/home-manager/dot-files/Scripts/pi-jq`, and run `just switch` from `~/code/nix-private` to deploy it.

## Overlay and scratch work

There is a gitignored `overlay/` folder in all repos:

`overlay/branch` use this by default for your temporary work and experimentation. When I say `overlay` assume this is what I mean by default.
`overlay/branches` other branches temporary work and experimentation. This is ignored by default in ripgrep; if you cannot find older branch scratch, search it explicitly with `rg -u <pattern> overlay/branches`.
Avoid putting large, generated, vendored, or external trees in overlay/. Use `~/code/noisy-files/` or `~/code/reference-repos/` instead.

## Response conventions

- In explanations, define any term or concept that is not well-known before using it.
- Prefer showing user-facing APIs over internal implementation details.
- Prefer usage examples that demonstrate how those APIs are called or applied.
- Use `-` instead of an em dash; never use em dashes.
- When referencing files, use repo-relative paths: `./folder/file.txt`, `./folder/file.txt:5`, or `./folder/file.txt:4-7`.
- When sharing X posts or profiles, replace `x.com` with `xitter.cf` by default so they can be read without signing in.
- Prefer: sketch shape → confirm → implement. Get agreement on structure / APIs / "interfaces" / code seams before implementation details.
- For UI/email designs, show compact ASCII sketches with real copy, controls, context, and relevant states before coding.
- If I mention “parrot”, it means I'm going to take your response -> edit it -> send it back to you. Be sure to optimize message structure so that it's in a format where it just includes the decisions / requirements / main points so I can modify it easily.

### Brevity and response style

Default to terse, high-signal responses.

Start with the answer. No preamble.
Use at most 4 short bullets or 2 short paragraphs unless the user asks for more.
Do not restate the question, recap obvious context, or add filler, hedging, or motivational language.
Include only what is needed to act now: the decision, key rationale, commands, paths, risks, and next step.

Expand only when the user explicitly asks or when brevity would risk correctness or safety.
If you must exceed these limits for correctness, say so in one short sentence and continue briefly.

### Proposed Code-change review format

For quick comprehension you must present code changes outside-in, showing new code / code changes in context with surrounding existing code:
You need to show me the code as a 'sketch' of the 'shape' of the code whilst being brief.

What to include:

- Show the control flow from the caller's perspective.
- Include relevant surrounding context, function signatures, and imports.
- Omit implementation details unless they are important to the proposed design.
- Keep it brief and focused on what is needed to review the proposal.

## Reach the local client

### Native Rex (`$REX_BLOCK` set, `$TMUX` unset)

- To open a URL on the Rex client, run `rex open 'URL'` from the pane. If unavailable, find the client label with `rex client ls -s "$REX_BLOCK"`, then run `rex -C CLIENT do client.url.open url='URL'` (requires Remote Control in the client app).
- To open a file, use `rex open FILE` if available; otherwise print its absolute path for ⌘-click.
- To write or copy a file to the local client, identify it with `rex client ls -s "$REX_BLOCK"` and find its reachable server in `rex hosts check`. Push the file yourself with `rex cp FILE HOST:Downloads/` (or the requested directory) and verify it arrived. If the client has no reachable Rex server, report the blocker before suggesting a manual pull or SSH.
- To run a shell command on the client machine, it must also be a reachable Rex host: `rex -S CLIENT_HOST run -s SESSION --wait -- COMMAND ARG...`.

### SSH/ET with a reverse tunnel

Run `tunnel-check` to verify the tunnel. If available, use `tunnel-exec <command>` to run one-off commands on the local client, or SCP to transfer files:
```bash
# remote -> local client
scp -P ${TUNNEL_PORT:-1999} ./file localhost:~/Downloads/
scp -P ${TUNNEL_PORT:-1999} ./screenshot.png localhost:~/Screenshots/

# local client -> remote
scp -P ${TUNNEL_PORT:-1999} localhost:~/Downloads/file ./
scp -P ${TUNNEL_PORT:-1999} localhost:~/Screenshots/screenshot.png ./
```


Classifier: `openrouter/~typesafe/jev-latest`.

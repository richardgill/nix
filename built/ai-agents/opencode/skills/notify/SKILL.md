---
name: notify
description: Send Richard a push notification
---

`notify 'message'` hands a Pi note to this machine's bridge. The bridge forwards the display text to Richard and the note stays in the Pi session.

- Use plain text. Keep it short (at most 4096 bytes, no control characters except tabs and newlines) and put any link on its own line as a bare URL.
- `--note` adds model context for Richard's reply without starting a turn (up to 8192 bytes). Include what happened, the exact target, IDs or links, and one conditional next step. Without `--note`, the message is also the context.
- Success means the bridge accepted the note, not that Telegram or Slack delivered it. Check the bridge before retrying.

```bash
notify $'owner/repo#812 · CI failed · retry pending\nhttps://github.com/owner/repo/pull/812' \
  --note 'In owner/repo#812 at abc123, job 456 failed in Actions run 123. If Richard says yes, rerun job 456 once. Do not push or change code.'
```

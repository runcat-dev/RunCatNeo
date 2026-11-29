# Claude Code Integration Sample

A minimal Python script that lets RunCat Neo's Custom Metrics card show your Claude Code session at a glance. Each time Claude Code runs its statusLine command, the script writes a Custom Metrics JSON snapshot to `~/.claude/runcat-usage.json` and prints the current model name as the terminal status line.

```text
Claude Code (statusLine) → runcat-statusline.py → runcat-usage.json → RunCat Neo
```

## Requirements

- RunCat Neo 1.0 or later.
- Claude Code.
- `python3`, which ships with the Xcode Command Line Tools.

## Setup

1. Copy the script and make it executable:
   ```bash
   cp runcat-statusline.py ~/.claude/runcat-statusline.py
   chmod +x ~/.claude/runcat-statusline.py
   ```
2. Register it in `~/.claude/settings.json`:
   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "/Users/YOU/.claude/runcat-statusline.py"
     }
   }
   ```
   Replace `/Users/YOU` with your home path. The shebang at the top of the script picks up `python3` automatically.
3. Start Claude Code and complete a turn. The script creates `~/.claude/runcat-usage.json`, then updates it as you use Claude Code.
4. In RunCat Neo, open **Settings → Metrics → Custom Metrics**, click **Add Custom Metrics Source**, choose `~/.claude/runcat-usage.json`, and click **Add**. The folder is hidden in the open panel — press `⌘⇧.` or `⌘⇧G` and type the path. The card appears on the dashboard immediately.
5. Optional: click the Metrics Bar and flip the source's toggle to show the context usage (`metricsBarValue`) directly in the menu bar.

### Already have a statusLine?

`~/.claude/settings.json` only allows a single `statusLine.command`, so combine yours and this one yourself. Asking Claude works well: "Here's my existing statusline script and the RunCat sample — write me one that does both" usually produces a clean merge in one shot.

## What it displays

- **Model** — the model name Claude Code reports for the session.
- **Context** — how much of the context window the latest API response used. This is also what `metricsBarValue` carries into the Metrics Bar.
- **5h**, **7d** — how much of each rate-limit window is consumed, followed by when it resets: `3% (~14:30)` when the reset falls on the same day, `3% (~7/22 03:00)` when it crosses into another day.

Claude Code reports rate limits only for Claude.ai subscriptions (Pro/Max/Ultra), and only after the session's first API response, so the 5h and 7d rows are absent until then.
Each window is reported independently, and one whose reset time is missing falls back to a plain percentage.

## How it works

Claude Code runs the `statusLine` command and passes the session data to it as JSON on stdin. The script picks out the values to show, writes the snapshot through a temporary file so RunCat Neo never reads a partial one, and prints the model name for the status line. Claude Code triggers the updates, so no separate schedule is needed.

## Customizing the output

The output JSON shape is documented in [`../../CustomMetricsSchema.md`](../../CustomMetricsSchema.md). Edit the `snapshot = {...}` block to add rows, change the card title, or pick a different SF Symbol.

`RUNCAT_OUT_FILE` overrides where the snapshot is written (default: `~/.claude/runcat-usage.json`).

## Troubleshooting

- Card stays at the same values → check when `~/.claude/runcat-usage.json` was last modified. If it doesn't update on every Claude Code turn, Claude Code isn't invoking the statusLine.
- File never appears → run the script by hand to see what it writes. This writes to a separate file, so the card's data is not overwritten:
  ```bash
  printf '{}' | RUNCAT_OUT_FILE=/tmp/runcat-usage-test.json ~/.claude/runcat-statusline.py && python3 -m json.tool /tmp/runcat-usage-test.json
  ```
  If this works, check the `statusLine` setting in `~/.claude/settings.json`.
- Card footer shows **Last updated: Failed** in red → the file became unreadable or contains invalid JSON. Confirm `~/.claude/runcat-usage.json` still exists, then run another Claude Code turn; the card recovers on the next successful read.

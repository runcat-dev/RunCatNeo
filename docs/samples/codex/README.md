# Codex Integration Sample

A small Python script that lets RunCat Neo's Custom Metrics card show the current Codex model, context-window usage, and account rate limits. Codex runs the script after each turn through a `Stop` lifecycle hook. The script reads the latest token-count event from the session transcript and writes a Custom Metrics JSON snapshot to `~/.codex/runcat-usage.json`.

```text
Codex (Stop hook + session transcript) → runcat-hook.py → runcat-usage.json → RunCat Neo
```

## Requirements

- RunCat Neo 1.0 or later.
- Codex with lifecycle hooks enabled.
- Sessions that report account rate limits. Other sessions, such as API-key or local-model sessions, can create the first snapshot but cannot update an existing one.
- `python3`, which ships with the Xcode Command Line Tools.

## Setup

1. Copy the script and make it executable:
   ```bash
   cp runcat-hook.py ~/.codex/runcat-hook.py
   chmod +x ~/.codex/runcat-hook.py
   ```
2. Register it in `~/.codex/hooks.json`:
   ```json
   {
     "hooks": {
       "Stop": [
         {
           "hooks": [
             {
               "type": "command",
               "command": "/Users/YOU/.codex/runcat-hook.py",
               "timeout": 5
             }
           ]
         }
       ]
     }
   }
   ```
   Replace `/Users/YOU` with your home path. If you already have `~/.codex/hooks.json`, add the inner entry to its existing `Stop` array instead of replacing the file.
3. Restart Codex, then use `/hooks` to review and trust the new hook if prompted.
4. Complete a turn in Codex. The script creates `~/.codex/runcat-usage.json` after the turn finishes.
5. In RunCat Neo, open **Settings → Metrics → Custom Metrics**, click **Add Custom Metrics Source**, choose `~/.codex/runcat-usage.json`, and click **Add**. The folder is hidden in the open panel — press `⌘⇧.` or `⌘⇧G` and type the path.
6. Optional: click the Metrics Bar and flip the source's toggle to show the context usage directly in the menu bar.

The hook feature is enabled by default in current Codex releases. If `/hooks` is unavailable, add this to `~/.codex/config.toml` and restart Codex:

```toml
[features]
hooks = true
```

## What it displays

- **Model** — the active model slug provided to the hook.
- **Context** — the latest context token count divided by the model's context-window size.
- **5h**, **7d**, or another duration — each rate-limit window included in the latest token-count event.

## How it works

After each turn, Codex runs the `Stop` hook and passes the model name and the path to the session transcript as JSON on stdin. The script reads the latest `token_count` event from that transcript and writes the snapshot through a temporary file so RunCat Neo never reads a partial one. Codex triggers the updates, so no separate schedule is needed.

If a snapshot already exists, sessions without a recognized token-count event or account rate limits leave the existing file untouched. This prevents concurrent API-key, local-model, or incomplete sessions from replacing account usage with a Model-only card. The script always exits successfully so a parsing failure does not interrupt Codex.

This sample uses Codex's local session transcript, whose format may change between Codex releases. If it stops working after an update, inspect the latest `token_count` event under `~/.codex/sessions/` and adjust the parser in `runcat-hook.py`.

## Customizing the output

The output JSON shape is documented in [`../../CustomMetricsSchema.md`](../../CustomMetricsSchema.md). Edit the `snapshot` dictionary to add rows, change the card title, or pick a different SF Symbol.

`RUNCAT_OUT_FILE` overrides where the snapshot is written (default: `~/.codex/runcat-usage.json`).

## Troubleshooting

- File never appears → run the script manually with a recent session transcript:
  ```bash
  transcript="$(find ~/.codex/sessions -name '*.jsonl' -type f -print0 \
    | xargs -0 stat -f '%m %N' \
    | sort -nr \
    | head -n 1 \
    | cut -d ' ' -f 2-)"
  printf '{"model":"Codex","transcript_path":"%s"}\n' "$transcript" \
    | ~/.codex/runcat-hook.py
  python3 -m json.tool ~/.codex/runcat-usage.json
  ```
- The card shows only **Model** → no valid snapshot existed before a transcript without a recognized `token_count` event was processed. Check that `transcript_path` exists and compare its latest token-count event with `latest_token_count()` in the script.
- Card stays at the same values → check that the latest `token_count` event contains account rate limits. Without them, the script leaves the existing file unchanged.
- The hook does not run → open `/hooks` in Codex and confirm the hook is enabled and trusted.
- Card footer shows **Last updated: Failed** in red → the file became unreadable or contains invalid JSON. If `~/.codex/runcat-usage.json` contains invalid JSON, remove it. Then complete another Codex turn; the card recovers on the next successful read.

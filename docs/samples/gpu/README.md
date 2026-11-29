# GPU Sample

A Python script that shows Apple Silicon GPU utilization and memory usage on RunCat Neo's Custom Metrics card and in the Metrics Bar. It reads the `AGXAccelerator` node of the IOKit registry with `ioreg`, so it needs no `sudo`, no network access, and no third party tools. The snapshot is written to `~/.runcat/gpu.json`, and a `launchd` LaunchAgent keeps the script running so the card refreshes every 2 seconds.

```text
ioreg (IOKit registry) → runcat-gpu.py → gpu.json → RunCat Neo
```

## Requirements

- RunCat Neo 1.2 or later, which is required for the line graph.
- Apple Silicon (M series). Intel Macs expose different accelerator classes and are not supported by this sample.
- `python3`, which ships with the Xcode Command Line Tools.

## Setup

1. Copy the script and make it executable:
   ```bash
   mkdir -p ~/.runcat
   cp runcat-gpu.py ~/.runcat/runcat-gpu.py
   chmod +x ~/.runcat/runcat-gpu.py
   ```
2. Run it once by hand and check the output:
   ```bash
   ~/.runcat/runcat-gpu.py && cat ~/.runcat/gpu.json
   ```
3. Register the LaunchAgent so it keeps updating:
   ```bash
   mkdir -p ~/Library/LaunchAgents
   cp dev.runcat.gpu-sample.plist ~/Library/LaunchAgents/dev.runcat.gpu-sample.plist
   ```
   Open the copied plist and replace `/Users/YOU` with your home path, then:
   ```bash
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/dev.runcat.gpu-sample.plist
   ```
4. In RunCat Neo, open **Settings → Metrics → Custom Metrics**, click **Add Custom Metrics Source**, choose `~/.runcat/gpu.json`, and click **Add**. The folder is hidden in the open panel, so press `⌘⇧.` or `⌘⇧G` and type the path. The card appears on the dashboard immediately.
5. Optional: click the Metrics Bar and flip the source's toggle to show GPU utilization (`metricsBarValue`, for example `24%`) directly in the menu bar.

To stop updating, unload the agent and remove its plist:

```bash
launchctl bootout gui/$(id -u)/dev.runcat.gpu-sample
rm ~/Library/LaunchAgents/dev.runcat.gpu-sample.plist
```

## What it displays

`ioreg -r -d 1 -w 0 -c AGXAccelerator` reports a `PerformanceStatistics` dictionary. The sample surfaces three of its entries:

| Row | Source key | Meaning |
|-----|-----------|---------|
| Utilization | `Device Utilization %` | Overall share of time the GPU was busy, with a line graph of up to 60 recent values |
| Memory in use | `In use system memory` | Memory currently held by the GPU |
| Memory allocated | `Alloc system memory` | Memory reserved for the GPU |

Apple Silicon uses unified memory, so the memory rows are drawn from the same pool the CPU uses rather than from dedicated video memory.

## How it works

`launchd` starts the script and keeps it running (`KeepAlive`). GPU load changes quickly, so the script rewrites the snapshot on its own timer, set by `--watch`, instead of exiting after each run. Each snapshot is written through a temporary file so RunCat Neo never reads a partial one.

The script keeps up to 60 utilization values in memory, the most the line graph can draw, and writes them to `normalizedValues` from oldest to newest. At the default 2-second interval, that covers about 2 minutes. Each percentage is divided by 100, so the bottom of the graph is 0% and the top is 100%. The history starts over when the script restarts. A line graph needs at least two values, so the first snapshot uses `normalizedValue` to draw a progress bar instead. Without `--watch`, the script always draws a progress bar.

## Customizing the output

The output JSON shape is documented in [`../../CustomMetricsSchema.md`](../../CustomMetricsSchema.md). `PerformanceStatistics` carries more entries than the three shown here, such as `Renderer Utilization %` and `Tiler Utilization %`, so adding a row is a one line edit in `build_snapshot`. Inspect what your machine reports with:

```bash
ioreg -r -d 1 -w 0 -c AGXAccelerator | grep PerformanceStatistics
```

`RUNCAT_OUT_FILE` overrides where the snapshot is written (default: `~/.runcat/gpu.json`). The `--watch` argument in the plist controls the update cadence. Without `--watch` the script writes one snapshot and exits, which lets you schedule it with `StartInterval` instead if you prefer.

For the LaunchAgent, set `RUNCAT_OUT_FILE` under `EnvironmentVariables` in the plist. To apply changes to the copied plist, run `launchctl bootout gui/$(id -u)/dev.runcat.gpu-sample`, then repeat the `bootstrap` command in step 3.

## Troubleshooting

- File never appears → run the script by hand (step 2). Errors print to stderr.
- `no AGXAccelerator PerformanceStatistics found` → the machine is not Apple Silicon, or the GPU driver exposes no statistics node.
- `PerformanceStatistics has no '…' entry` → a macOS update renamed or removed that key. The script stops writing instead of reporting 0%, so the card keeps its last snapshot and its relative time keeps growing. Inspect the keys with the `ioreg` command above and update `build_snapshot`.
- File exists but stops updating → check the agent is loaded: `launchctl print gui/$(id -u)/dev.runcat.gpu-sample`. If it is, run the script by hand (step 2) to see the error, since the LaunchAgent does not keep stderr.
- Card footer shows **Last updated: Failed** in red → the file became unreadable or contains invalid JSON. Re-run the script by hand (step 2); the card recovers on the next successful read.

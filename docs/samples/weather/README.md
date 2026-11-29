# Weather Sample

A Python script that shows the current temperature, chance of rain, and humidity on RunCat Neo's Custom Metrics card, and the temperature in the Metrics Bar. It fetches the weather from the [Open-Meteo API](https://open-meteo.com/) — no account, no API key — writes a Custom Metrics JSON snapshot to `~/.runcat/weather.json`, and a `launchd` LaunchAgent re-runs it every hour.

```text
Open-Meteo API → update-weather.py → weather.json → RunCat Neo
```

## Requirements

- RunCat Neo 1.2 or later, which is required for the attribution link.
- `python3`, which ships with the Xcode Command Line Tools.
- Non-commercial use, as defined in Open-Meteo's [terms](https://open-meteo.com/en/terms).

## Setup

1. Copy the script and make it executable:
   ```bash
   mkdir -p ~/.runcat
   cp update-weather.py ~/.runcat/update-weather.py
   chmod +x ~/.runcat/update-weather.py
   ```
   The script shows the weather in Tokyo. For another place, change `LATITUDE` and `LONGITUDE` in the copied script. The coordinates are sent to Open-Meteo and may stay in its server logs for up to 90 days, so use those of your city rather than your exact location.
2. Run it once by hand and check the output:
   ```bash
   ~/.runcat/update-weather.py && cat ~/.runcat/weather.json
   ```
3. Register the LaunchAgent so it keeps running every hour:
   ```bash
   mkdir -p ~/Library/LaunchAgents
   cp dev.runcat.weather-sample.plist ~/Library/LaunchAgents/dev.runcat.weather-sample.plist
   ```
   Open the copied plist and replace `/Users/YOU` with your home path, then:
   ```bash
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/dev.runcat.weather-sample.plist
   ```
4. In RunCat Neo, open **Settings → Metrics → Custom Metrics**, click **Add Custom Metrics Source**, choose `~/.runcat/weather.json`, and click **Add**. The folder is hidden in the open panel — press `⌘⇧.` or `⌘⇧G` and type the path. The card appears on the dashboard immediately.
5. Optional: click the Metrics Bar and flip the source's toggle to show the temperature (`metricsBarValue`, e.g. `18°C`) directly in the menu bar.

To stop updating, unload the agent and remove its plist:

```bash
launchctl bootout gui/$(id -u)/dev.runcat.weather-sample
rm ~/Library/LaunchAgents/dev.runcat.weather-sample.plist
```

## What it displays

- **Temperature** — the current temperature, rounded to the nearest degree. This is also what `metricsBarValue` carries into the Metrics Bar.
- **Chance of rain** — the highest hourly precipitation probability for 24 hours, starting with the current hour. Precipitation also includes snow.
- **Humidity** — the current relative humidity.
- **Weather data** — the source of the data, linked to Open-Meteo with `url`.

## How it works

`launchd` runs the script at the interval set by `StartInterval`. Each run fetches all the values in one request, writes one snapshot through a temporary file so RunCat Neo never reads a partial one, and exits. If a request fails or a value is missing, the script leaves the last snapshot in place.

Each precipitation probability covers the hour before its timestamp, so the first value is for an hour that has already passed. The script requests 25 values and skips the first one.

Open-Meteo returns percentages from 0 to 100. The script divides them by 100 to get the `normalizedValue` for each progress bar.

[Weather data by Open-Meteo.com](https://open-meteo.com/) is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The script rounds the temperature and picks the highest precipitation probability. Open-Meteo requires attribution with a link, so keep the `Weather data` row and its `url` on the card. See its [licence](https://open-meteo.com/en/licence) and [terms](https://open-meteo.com/en/terms), which also list the request limits.

## Customizing the output

The output JSON shape is documented in [`../../CustomMetricsSchema.md`](../../CustomMetricsSchema.md). Edit `build_snapshot` to add rows, change the card title, or pick a different SF Symbol.

`RUNCAT_OUT_FILE` overrides where the snapshot is written (default: `~/.runcat/weather.json`). `StartInterval` in the plist controls the update cadence.

For the LaunchAgent, set `RUNCAT_OUT_FILE` under `EnvironmentVariables` in the plist. To apply changes to the copied plist, run `launchctl bootout gui/$(id -u)/dev.runcat.weather-sample`, then repeat the `bootstrap` command in step 3.

## Troubleshooting

- File never appears → run the script by hand (step 2). Errors print to stderr.
- `the response has …` → Open-Meteo did not return a value the script needs. Run it again later. If the error continues, check that the coordinates are correct.
- `HTTP Error 429` → Open-Meteo's request limit was reached. Wait before trying again.
- `CERTIFICATE_VERIFY_FAILED` → your `python3` cannot find its root certificates. Try `/usr/bin/python3 ~/.runcat/update-weather.py`.
- File exists but stops updating → check the agent is loaded: `launchctl print gui/$(id -u)/dev.runcat.weather-sample`. If it is, run the script by hand (step 2) to see the error, since the LaunchAgent does not keep stderr.
- Card footer shows **Last updated: Failed** in red → the file became unreadable or contains invalid JSON. Re-run the script by hand (step 2); the card recovers on the next successful read.

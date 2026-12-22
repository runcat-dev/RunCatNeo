# Weather Sample (QWeather)

A Python script that shows the current temperature, chance of rain, and humidity on RunCat Neo's Custom Metrics card, and the temperature in the Metrics Bar. It fetches the weather from the [QWeather API](https://dev.qweather.com/) — a dedicated API Host, a project, and a credential are required — writes a Custom Metrics JSON snapshot to `~/.runcat/weather-qweather.json`, and a `launchd` LaunchAgent re-runs it every hour.

```text
QWeather API → update-weather.py → weather-qweather.json → RunCat Neo
```

## Requirements

- RunCat Neo 1.2 or later, which is required for the attribution link.
- `python3` 3.9 or later, which ships with the Xcode Command Line Tools, plus the `PyJWT` and `cryptography` packages:
  ```bash
  python3 -m pip install --user PyJWT cryptography
  ```
- A QWeather account with a project and an Ed25519 JWT credential. See [QWeather JWT authentication](https://dev.qweather.com/docs/configuration/authentication/#json-web-token) for how to generate the key pair and upload the public key. Each run makes two API requests, which count against the account's quota.
- An OpenSSL 3 or later command line for generating the key pair. The `openssl` shipped with macOS is LibreSSL and does not support Ed25519; install OpenSSL with Homebrew (`brew install openssl@3`) and call it by full path if the command below fails.

## Setup

1. Generate an Ed25519 key pair, upload the public key to QWeather, and copy the script:
   ```bash
   mkdir -p ~/.runcat
   openssl genpkey -algorithm ED25519 -out ~/.runcat/ed25519-private.pem
   openssl pkey -pubout -in ~/.runcat/ed25519-private.pem > ~/.runcat/ed25519-public.pem
   chmod 600 ~/.runcat/ed25519-private.pem
   cp update-weather.py ~/.runcat/update-weather-qweather.py
   chmod +x ~/.runcat/update-weather-qweather.py
   ```
   In the QWeather console, open your project, click **Add Credential**, choose **JSON Web Token**, and paste the full contents of `ed25519-public.pem`. The console shows the credential's SHA-256 so you can confirm the right key was uploaded. The script shows the weather in Tokyo. For another place, change `LATITUDE` and `LONGITUDE` in the copied script. Coordinates are rounded to two decimals and sent to QWeather.
2. Export the QWeather settings in the shell you test with:
   ```bash
   export QWEATHER_API_HOST="abcxyz.qweatherapi.com"   # API Host from the console settings
   export QWEATHER_DEVELOPER_ID="Q12345ABCD"            # developer ID from the console settings
   export QWEATHER_PROJECT_ID="ABCDE23456"              # project ID from the console project
   export QWEATHER_CREDENTIAL_ID="ABCDE12345"           # credential ID created for the project
   export QWEATHER_PRIVATE_KEY_PATH="$HOME/.runcat/ed25519-private.pem"
   ```
   The API Host is part of authentication, so the script refuses a value that includes a scheme or path. The shared public hosts (`api.qweather.com`, `devapi.qweather.com`) are being retired; use the dedicated host from the console settings.
3. Run it once by hand and check the output:
   ```bash
   ~/.runcat/update-weather-qweather.py && cat ~/.runcat/weather-qweather.json
   ```
4. Register the LaunchAgent so it keeps running every hour:
   ```bash
   mkdir -p ~/Library/LaunchAgents
   cp dev.runcat.weather-qweather-sample.plist ~/Library/LaunchAgents/dev.runcat.weather-qweather-sample.plist
   ```
   `launchd` does not inherit your shell environment. Open the copied plist and replace `/Users/YOU` with your home path, then fill the `QWEATHER_*` values under `EnvironmentVariables`. After that:
   ```bash
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/dev.runcat.weather-qweather-sample.plist
   ```
5. In RunCat Neo, open **Settings → Metrics → Custom Metrics**, click **Add Custom Metrics Source**, choose `~/.runcat/weather-qweather.json`, and click **Add**. The folder is hidden in the open panel — press `⌘⇧.` or `⌘⇧G` and type the path. The card appears on the dashboard immediately.
6. Optional: click the Metrics Bar and flip the source's toggle to show the temperature (`metricsBarValue`, e.g. `18°C`) directly in the menu bar.

To stop updating, unload the agent and remove its plist:

```bash
launchctl bootout gui/$(id -u)/dev.runcat.weather-qweather-sample
rm ~/Library/LaunchAgents/dev.runcat.weather-qweather-sample.plist
```

## What it displays

- **Temperature** — the current temperature, rounded to the nearest degree. This is also what `metricsBarValue` carries into the Metrics Bar.
- **Chance of rain** — the highest hourly precipitation probability across the next 24 hours, starting with the current hour. Precipitation also includes snow.
- **Humidity** — the current relative humidity.
- **Weather data** — the source of the data, linked to the first attribution URL QWeather returns.
- **Attribution** — every string QWeather lists in `metadata.attributions`, joined with semicolons. This row only appears when the API returns at least one entry.

## How it works

`launchd` runs the script at the interval set by `StartInterval`. Each run creates a fresh JWT (issued 30 seconds in the past, valid for 15 minutes), fetches the current weather and the hourly forecast in two requests, writes one snapshot through a temporary file so RunCat Neo never reads a partial one, and exits. If a request fails or a value is missing, the script leaves the last snapshot in place.

The script asks the hourly endpoint for 25 entries, drops the ones whose `forecastTime` is before the start of the current hour, sorts the rest by time, and takes the first 24. The window therefore starts with the current hour. QWeather does not document whether an entry covers the hour before or after its timestamp, so the script does not skip the first entry the way the Open-Meteo sample does.

QWeather returns humidity and precipitation probability as fractions from 0 to 1. The script uses them directly as `normalizedValue` and multiplies them by 100 for the display text.

QWeather compresses every response with gzip, so the script decompresses the body itself before parsing it.

QWeather requires the attribution “QWeather” and the complete contents of `metadata.attributions` wherever its data is shown, so keep the `Weather data` and `Attribution` rows on the card. See [QWeather attribution](https://dev.qweather.com/docs/terms/attribution/).

## Customizing the output

The output JSON shape is documented in [`../../CustomMetricsSchema.md`](../../CustomMetricsSchema.md). Edit `build_snapshot` to add rows, change the card title, or pick a different SF Symbol.

`RUNCAT_OUT_FILE` overrides where the snapshot is written (default: `~/.runcat/weather-qweather.json`). `StartInterval` in the plist controls the update cadence. The `QWEATHER_*` variables are read on every run, so changing a value in the plist takes effect after the agent is reloaded.

## Troubleshooting

- File never appears → run the script by hand (step 3). Errors print to stderr.
- `the QWEATHER_… environment variable is not set` → export the variables or add them to the plist's `EnvironmentVariables`.
- `No module named 'jwt'` → the `PyJWT` package is missing for the Python running the script. Install it with `python3 -m pip install --user PyJWT cryptography` for that same interpreter; if `pip` refuses ("externally-managed-environment"), use `python3 -m pip install --user --break-system-packages PyJWT cryptography` or install through Homebrew.
- `QWeather returned HTTP 401` → the JWT was rejected. Check the credential ID, project ID, developer ID, and that the private key matches the public key uploaded to the console.
- `QWeather returned HTTP 403: Invalid Host` → the API Host does not belong to your account. Copy it from the console settings.
- `QWeather returned HTTP 429` → the request limit was reached. Wait before trying again.
- `the response has no …` → QWeather did not return a value the script needs. Run it again later.
- File exists but stops updating → check the agent is loaded: `launchctl print gui/$(id -u)/dev.runcat.weather-qweather-sample`. If it is, run the script by hand (step 3) to see the error, since the LaunchAgent does not keep stderr.
- Card footer shows **Last updated: Failed** in red → the file became unreadable or contains invalid JSON. Re-run the script by hand (step 3); the card recovers on the next successful read.

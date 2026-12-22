# Weather Sample (QWeather)

Shows the current temperature, chance of rain, and humidity on RunCat Neo's Custom Metrics card, and the temperature in the Metrics Bar. Fetches weather data from the [QWeather API](https://dev.qweather.com/) and writes `~/.runcat/weather-qweather.json` on an hourly `launchd` schedule.

```text
QWeather API → update-weather.py → weather-qweather.json → RunCat Neo
```

## Requirements

- RunCat Neo 1.2 or later (required for the attribution link).
- `python3` 3.9 or later (included with Xcode Command Line Tools) with `PyJWT` and `cryptography`:
  ```bash
  python3 -m pip install --user PyJWT cryptography
  ```
  If `pip` reports `externally-managed-environment`, pass `--break-system-packages` or install via Homebrew.
- A QWeather account with a dedicated API Host, project, and Ed25519 JWT credential ([QWeather JWT documentation](https://dev.qweather.com/docs/configuration/authentication/#json-web-token)). Each run makes two API requests.
- OpenSSL 3 or later to generate the Ed25519 key pair. macOS ships LibreSSL, which lacks Ed25519; install `brew install openssl@3` and call its binary by full path if `openssl genpkey` fails.

## Setup

1. Generate an Ed25519 key pair and install the script:
   ```bash
   mkdir -p ~/.runcat
   openssl genpkey -algorithm ED25519 -out ~/.runcat/ed25519-private.pem
   openssl pkey -pubout -in ~/.runcat/ed25519-private.pem > ~/.runcat/ed25519-public.pem
   chmod 600 ~/.runcat/ed25519-private.pem
   cp update-weather.py ~/.runcat/update-weather-qweather.py
   chmod +x ~/.runcat/update-weather-qweather.py
   ```
   In the QWeather console, open your project, click **Add Credential → JSON Web Token**, and paste the contents of `ed25519-public.pem`. To change the default Tokyo location, edit `LATITUDE` and `LONGITUDE` in `~/.runcat/update-weather-qweather.py`.

2. Export your QWeather settings (use the dedicated API Host from console settings without a scheme or path):
   ```bash
   export QWEATHER_API_HOST="abcxyz.qweatherapi.com"
   export QWEATHER_DEVELOPER_ID="Q12345ABCD"
   export QWEATHER_PROJECT_ID="ABCDE23456"
   export QWEATHER_CREDENTIAL_ID="ABCDE12345"
   export QWEATHER_PRIVATE_KEY_PATH="$HOME/.runcat/ed25519-private.pem"
   ```

3. Run the script once to verify the output:
   ```bash
   ~/.runcat/update-weather-qweather.py && cat ~/.runcat/weather-qweather.json
   ```

4. Install and load the LaunchAgent (`launchd` does not inherit shell variables; edit the copied plist to replace `/Users/YOU` and fill in `EnvironmentVariables` first):
   ```bash
   mkdir -p ~/Library/LaunchAgents
   cp dev.runcat.weather-qweather-sample.plist ~/Library/LaunchAgents/dev.runcat.weather-qweather-sample.plist
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/dev.runcat.weather-qweather-sample.plist
   ```

5. In RunCat Neo, open **Settings → Metrics → Custom Metrics → Add Custom Metrics Source**, select `~/.runcat/weather-qweather.json` (press `⌘⇧.` or `⌘⇧G` to reveal hidden folders), and click **Add**. Optionally enable the source's toggle in the Metrics Bar to show the temperature in the menu bar.

To uninstall, unload the agent and remove the plist:
```bash
launchctl bootout gui/$(id -u)/dev.runcat.weather-qweather-sample
rm ~/Library/LaunchAgents/dev.runcat.weather-qweather-sample.plist
```

## What it displays

| Row | Value |
| --- | --- |
| **Temperature** | Current temperature rounded to the nearest degree (also shown in the Metrics Bar via `metricsBarValue`). |
| **Chance of rain** | Highest hourly precipitation probability across the next 24 hours, starting from the current hour. |
| **Humidity** | Current relative humidity. |
| **Weather data** | Linked to the first HTTPS attribution URL returned by QWeather (defaults to `https://www.qweather.com/`). |
| **Attribution** | Semicolon-joined `metadata.attributions` entries from the API response (shown when non-empty). |

## How it works

`launchd` runs `update-weather-qweather.py` at the interval set by `StartInterval`. Each run signs an Ed25519 JWT, fetches the current weather and 24-hour forecast, and writes the snapshot atomically through a temporary file. On error, the previous snapshot remains in place.

QWeather requires displaying "QWeather" and `metadata.attributions` wherever its data appears; keep the **Weather data** and **Attribution** rows on the card ([QWeather attribution terms](https://dev.qweather.com/docs/terms/attribution/)).

## Customizing the output

The JSON format is documented in [`../../CustomMetricsSchema.md`](../../CustomMetricsSchema.md). Edit `build_snapshot` to adjust rows, card title, or SF Symbol.

Set `RUNCAT_OUT_FILE` to change the output path (default: `~/.runcat/weather-qweather.json`) and `StartInterval` in the plist to change the update interval. Reload the agent (`bootout` then `bootstrap`) after editing the plist.

## Troubleshooting

| Symptom / Error | Fix |
| --- | --- |
| Snapshot file never appears | Run `~/.runcat/update-weather-qweather.py` by hand to see errors on stderr. |
| `the QWEATHER_… environment variable is not set` | Export the variable in your shell or set it under `EnvironmentVariables` in the plist. |
| `No module named 'jwt'` | Install `PyJWT` and `cryptography` for the Python interpreter running the script. |
| `QWeather returned HTTP 401` | Verify `QWEATHER_CREDENTIAL_ID`, `QWEATHER_PROJECT_ID`, `QWEATHER_DEVELOPER_ID`, and that the private key matches the uploaded public key. |
| `QWeather returned HTTP 403: Invalid Host` | Copy your dedicated API Host from the QWeather console settings. |
| `QWeather returned HTTP 429` | API quota reached; wait before retrying. |
| `the response has no …` / `invalid response …` | QWeather returned an unexpected payload; retry later. |
| File stops updating | Check `launchctl print gui/$(id -u)/dev.runcat.weather-qweather-sample`; if loaded, run the script by hand to view stderr. |
| Card shows **Last updated: Failed** | The JSON file is unreadable or malformed; re-run the script by hand to overwrite it. |

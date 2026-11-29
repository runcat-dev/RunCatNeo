#!/usr/bin/env python3
"""
RunCat Neo - weather sample.

Fetches the current weather and the chance of rain from the Open-Meteo API and
writes ~/.runcat/weather.json shaped like:

    {
      "title": "Weather",
      "symbol": "cloud.sun.fill",
      "metricsBarValue": "18°C",
      "metrics": [
        {"title": "Temperature",    "formattedValue": "18°C"},
        {"title": "Chance of rain", "formattedValue": "20%", "normalizedValue": 0.2},
        {"title": "Humidity",       "formattedValue": "55%", "normalizedValue": 0.55},
        {"title": "Weather data",   "formattedValue": "Open-Meteo.com", "url": "https://open-meteo.com/"}
      ],
      "lastUpdatedDate": "2026-06-05T04:50:40Z"
    }
"""

import json
import os
import sys
import tempfile
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

OUTPUT_FILE = Path(
    os.environ.get("RUNCAT_OUT_FILE", str(Path.home() / ".runcat" / "weather.json"))
)
API_URL = "https://api.open-meteo.com/v1/forecast"
LATITUDE = 35.68
LONGITUDE = 139.77


def fetch_forecast():
    query = urllib.parse.urlencode(
        {
            "latitude": LATITUDE,
            "longitude": LONGITUDE,
            "current": "temperature_2m,relative_humidity_2m",
            "hourly": "precipitation_probability",
            "forecast_hours": 25,
        }
    )
    request = urllib.request.Request(
        f"{API_URL}?{query}", headers={"User-Agent": "runcat-sample"}
    )
    with urllib.request.urlopen(request, timeout=15) as response:
        return json.load(response)


def current_value(forecast, key):
    value = forecast["current"].get(key)
    if value is None:
        raise RuntimeError(f"the response has no {key!r} value")
    return value


def highest_precipitation_probability(forecast):
    """Skip the first value: each one covers the hour before its timestamp."""
    probabilities = forecast["hourly"]["precipitation_probability"][1:]
    if not probabilities or None in probabilities:
        raise RuntimeError("the response has missing 'precipitation_probability' values")
    return max(probabilities)


def percent(title, value):
    return {
        "title": title,
        "formattedValue": f"{value:g}%",
        "normalizedValue": round(value / 100, 4),
    }


def build_snapshot():
    forecast = fetch_forecast()
    temperature = f"{round(current_value(forecast, 'temperature_2m'))}°C"

    return {
        "title": "Weather",
        "symbol": "cloud.sun.fill",
        "metricsBarValue": temperature,
        "metrics": [
            {"title": "Temperature", "formattedValue": temperature},
            percent("Chance of rain", highest_precipitation_probability(forecast)),
            percent("Humidity", current_value(forecast, "relative_humidity_2m")),
            {
                "title": "Weather data",
                "formattedValue": "Open-Meteo.com",
                "url": "https://open-meteo.com/",
            },
        ],
        "lastUpdatedDate": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }


def write(snapshot):
    """Write via a temporary file so RunCat Neo never reads a partial snapshot."""
    OUTPUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    file_descriptor, temporary_path = tempfile.mkstemp(
        prefix=".runcat-", dir=str(OUTPUT_FILE.parent)
    )
    with os.fdopen(file_descriptor, "w", encoding="utf-8") as file:
        json.dump(snapshot, file, ensure_ascii=False)
    os.replace(temporary_path, OUTPUT_FILE)


def main():
    try:
        write(build_snapshot())
    except Exception as error:
        print(f"update-weather: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

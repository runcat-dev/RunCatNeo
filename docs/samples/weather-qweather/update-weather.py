#!/usr/bin/env python3
"""
RunCat Neo - weather sample using the QWeather API.

Fetches the current weather and the chance of rain from QWeather and writes
~/.runcat/weather-qweather.json shaped like:

    {
      "title": "Weather",
      "symbol": "cloud.sun.fill",
      "metricsBarValue": "18°C",
      "metrics": [
        {"title": "Temperature",    "formattedValue": "18°C"},
        {"title": "Chance of rain", "formattedValue": "20%", "normalizedValue": 0.2},
        {"title": "Humidity",       "formattedValue": "55%", "normalizedValue": 0.55},
        {"title": "Weather data",   "formattedValue": "QWeather", "url": "https://www.qweather.com/"},
        {"title": "Attribution",    "formattedValue": "https://developer.qweather.com/attribution.html"}
      ],
      "lastUpdatedDate": "2026-06-05T04:50:40Z"
    }

QWeather authenticates every request with a short-lived Ed25519 JWT, so the
script reads its API Host, developer ID, project ID, credential ID and private
key file path from the QWEATHER_* environment variables.
"""

import gzip
import json
import math
import os
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zlib
from datetime import datetime, timezone
from pathlib import Path

import jwt

OUTPUT_FILE = Path(
    os.environ.get("RUNCAT_OUT_FILE", str(Path.home() / ".runcat" / "weather-qweather.json"))
)
API_HOST_ENV = "QWEATHER_API_HOST"
DEVELOPER_ID_ENV = "QWEATHER_DEVELOPER_ID"
PROJECT_ID_ENV = "QWEATHER_PROJECT_ID"
CREDENTIAL_ID_ENV = "QWEATHER_CREDENTIAL_ID"
PRIVATE_KEY_PATH_ENV = "QWEATHER_PRIVATE_KEY_PATH"
LATITUDE = 35.68
LONGITUDE = 139.77
FORECAST_HOURS = 24
TOKEN_LIFETIME_SECONDS = 900
REQUEST_TIMEOUT_SECONDS = 15


def required_env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        raise RuntimeError(f"the {name} environment variable is not set")
    return value


def api_host():
    host = required_env(API_HOST_ENV)
    if any(
        not label or not all(part.isascii() and part.isalnum() for part in label.split("-"))
        for label in host.split(".")
    ):
        raise RuntimeError(
            f"{API_HOST_ENV} must contain the API Host only, for example abcxyz.qweatherapi.com"
        )
    return host


def private_key_pem():
    path = required_env(PRIVATE_KEY_PATH_ENV)
    try:
        return Path(path).expanduser().read_text(encoding="utf-8")
    except OSError as error:
        raise RuntimeError(
            f"cannot read the private key file {path}: {error.strerror}"
        ) from error


def create_token(now):
    """Sign the JWT described by the QWeather authentication documentation."""
    issued_at = int(now.timestamp()) - 30
    try:
        return jwt.encode(
            {
                "iss": required_env(DEVELOPER_ID_ENV),
                "sub": required_env(PROJECT_ID_ENV),
                "iat": issued_at,
                "exp": issued_at + TOKEN_LIFETIME_SECONDS,
            },
            private_key_pem(),
            algorithm="EdDSA",
            headers={"kid": required_env(CREDENTIAL_ID_ENV)},
        )
    except jwt.PyJWTError as error:
        raise RuntimeError(
            "the private key could not be used for Ed25519 signing; generate one with: "
            "openssl genpkey -algorithm ED25519 -out ed25519-private.pem"
        ) from error


def decode_body(body, encoding):
    if "gzip" in encoding.lower():
        try:
            return gzip.decompress(body)
        except (EOFError, OSError, zlib.error) as error:
            raise RuntimeError("the response body is not valid gzip data") from error
    return body


def error_title(error):
    try:
        body = decode_body(error.read(), error.headers.get("Content-Encoding", ""))
        payload = json.loads(body)
    except (OSError, RuntimeError, ValueError, zlib.error):
        return ""
    problem = payload.get("error") if isinstance(payload, dict) else None
    if not isinstance(problem, dict):
        return ""
    return str(problem.get("title", ""))


def fetch_json(host, path, query, token):
    url = f"https://{host}{path}"
    if query:
        url = f"{url}?{urllib.parse.urlencode(query)}"
    request = urllib.request.Request(
        url,
        headers={
            "Authorization": f"Bearer {token}",
            "Accept-Encoding": "gzip",
            "User-Agent": "runcat-sample",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=REQUEST_TIMEOUT_SECONDS) as response:
            body = decode_body(response.read(), response.headers.get("Content-Encoding", ""))
    except urllib.error.HTTPError as error:
        title = error_title(error)
        message = f"QWeather returned HTTP {error.code}" + (f": {title}" if title else "")
        raise RuntimeError(message) from error
    except urllib.error.URLError as error:
        raise RuntimeError(f"cannot reach QWeather at {host}: {error.reason}") from error
    try:
        payload = json.loads(body)
    except ValueError as error:
        raise RuntimeError(f"the response for {path} is not valid JSON") from error
    if not isinstance(payload, dict):
        raise RuntimeError(f"the response for {path} is not a JSON object")
    return payload


def object_value(container, key):
    value = container.get(key)
    if not isinstance(value, dict):
        raise RuntimeError(f"the response has no {key!r} object")
    return value


def number_value(container, key):
    value = container.get(key)
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise RuntimeError(f"the response has no numeric {key!r} value")
    value = float(value)
    if not math.isfinite(value):
        raise RuntimeError(f"the response has a non-finite {key!r} value: {value}")
    return value


def fraction_value(container, key):
    value = number_value(container, key)
    if not 0 <= value <= 1:
        raise RuntimeError(f"the response has an out-of-range {key!r} value: {value}")
    return value


def celsius_value(container, key):
    measurement = object_value(container, key)
    unit = measurement.get("unit")
    if unit is not None and unit != "°C":
        raise RuntimeError(
            f"the response reports {key!r} in {unit!r} instead of °C"
        )
    return number_value(measurement, "value")


def forecast_time(entry):
    value = entry.get("forecastTime")
    if not isinstance(value, str):
        raise RuntimeError("the hourly forecast entry has no 'forecastTime' value")
    try:
        parsed = datetime.fromisoformat(
            value[:-1] + "+00:00" if value.endswith(("Z", "z")) else value
        )
    except ValueError as error:
        raise RuntimeError(
            f"the hourly forecast entry has an invalid 'forecastTime': {value}"
        ) from error
    if parsed.tzinfo is None:
        raise RuntimeError(
            f"the hourly forecast entry has a 'forecastTime' without a UTC offset: {value}"
        )
    return parsed.astimezone(timezone.utc)


def highest_precipitation_probability(hourly, now):
    hours = hourly.get("hours")
    if not isinstance(hours, list) or not hours:
        raise RuntimeError("the response has no hourly forecast")
    current_hour = now.replace(minute=0, second=0, microsecond=0)
    upcoming = []
    for entry in hours:
        if not isinstance(entry, dict):
            raise RuntimeError("the hourly forecast contains an entry that is not an object")
        moment = forecast_time(entry)
        if moment >= current_hour:
            upcoming.append((moment, entry))
    upcoming.sort(key=lambda item: item[0])
    if not upcoming:
        raise RuntimeError("the hourly forecast has no hour at or after the current hour")
    probabilities = []
    for _, entry in upcoming[:FORECAST_HOURS]:
        precipitation = object_value(entry, "precipitation")
        probabilities.append(fraction_value(precipitation, "probability"))
    return max(probabilities)


def attributions(*payloads):
    values = []
    for payload in payloads:
        metadata = payload.get("metadata")
        entries = metadata.get("attributions") if isinstance(metadata, dict) else None
        for entry in entries if isinstance(entries, list) else []:
            if isinstance(entry, str) and entry.strip() and entry.strip() not in values:
                values.append(entry.strip())
    return values


def attribution_link(values):
    for value in values:
        parsed = urllib.parse.urlsplit(value)
        if parsed.scheme == "https" and parsed.netloc:
            return value
    return "https://www.qweather.com/"


def percent(title, fraction):
    return {
        "title": title,
        "formattedValue": f"{round(fraction * 100, 1):g}%",
        "normalizedValue": round(fraction, 4),
    }


def build_snapshot():
    host = api_host()
    now = datetime.now(timezone.utc)
    token = create_token(now)
    coordinates = f"{LATITUDE:.2f}/{LONGITUDE:.2f}"
    current = fetch_json(host, f"/weather/v1/current/{coordinates}", None, token)
    hourly = fetch_json(
        host,
        f"/weather/v1/hourly/{coordinates}",
        {"hours": str(FORECAST_HOURS + 1)},
        token,
    )
    temperature = f"{round(celsius_value(current, 'temperature'))}°C"
    sources = attributions(current, hourly)
    metrics = [
        {"title": "Temperature", "formattedValue": temperature},
        percent("Chance of rain", highest_precipitation_probability(hourly, now)),
        percent("Humidity", fraction_value(current, "humidity")),
        {
            "title": "Weather data",
            "formattedValue": "QWeather",
            "url": attribution_link(sources),
        },
    ]
    if sources:
        metrics.append({"title": "Attribution", "formattedValue": "; ".join(sources)})
    return {
        "title": "Weather",
        "symbol": "cloud.sun.fill",
        "metricsBarValue": temperature,
        "metrics": metrics,
        "lastUpdatedDate": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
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

#!/usr/bin/env python3
"""RunCat Neo weather sample using the QWeather API (see docs/CustomMetricsSchema.md)."""

import gzip
import json
import os
import re
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zlib
from datetime import datetime, timezone
from pathlib import Path

import jwt

OUTPUT_FILE = Path(os.environ.get("RUNCAT_OUT_FILE", str(Path.home() / ".runcat" / "weather-qweather.json")))
LATITUDE = 35.68
LONGITUDE = 139.77
FORECAST_HOURS = 24


def env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        raise RuntimeError(f"the {name} environment variable is not set")
    return value


def api_host():
    host = env("QWEATHER_API_HOST")
    if not re.fullmatch(r"[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*", host):
        raise RuntimeError("QWEATHER_API_HOST must contain the API Host only, e.g. abcxyz.qweatherapi.com")
    return host


def create_token(now):
    """Sign the short-lived Ed25519 JWT required by QWeather."""
    key_path = env("QWEATHER_PRIVATE_KEY_PATH")
    try:
        pem = Path(key_path).expanduser().read_text(encoding="utf-8")
    except OSError as error:
        raise RuntimeError(f"cannot read private key {key_path}: {error.strerror}") from error
    issued_at = int(now.timestamp()) - 30
    try:
        return jwt.encode(
            {"iss": env("QWEATHER_DEVELOPER_ID"), "sub": env("QWEATHER_PROJECT_ID"), "iat": issued_at, "exp": issued_at + 900},
            pem,
            algorithm="EdDSA",
            headers={"kid": env("QWEATHER_CREDENTIAL_ID")},
        )
    except jwt.PyJWTError as error:
        raise RuntimeError("private key cannot sign Ed25519 JWT; generate with: openssl genpkey -algorithm ED25519 -out ed25519-private.pem") from error


def parse_json(raw, encoding, path):
    if "gzip" in encoding.lower():
        raw = gzip.decompress(raw)
    payload = json.loads(raw)
    if not isinstance(payload, dict):
        raise TypeError(f"the response for {path} is not a JSON object")
    return payload


def fetch_json(host, path, token, query=None):
    url = f"https://{host}{path}" + (f"?{urllib.parse.urlencode(query)}" if query else "")
    headers = {"Authorization": f"Bearer {token}", "Accept-Encoding": "gzip", "User-Agent": "runcat-sample"}
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=15) as resp:
            return parse_json(resp.read(), resp.headers.get("Content-Encoding", ""), path)
    except urllib.error.HTTPError as error:
        try:
            body = parse_json(error.read(), error.headers.get("Content-Encoding", ""), path)
            title = str((body.get("error") or {}).get("title", ""))
        except (AttributeError, EOFError, OSError, TypeError, ValueError, zlib.error):
            title = ""
        raise RuntimeError(f"QWeather returned HTTP {error.code}" + (f": {title}" if title else "")) from error
    except urllib.error.URLError as error:
        raise RuntimeError(f"cannot reach QWeather at {host}: {error.reason}") from error
    except (EOFError, OSError, ValueError, zlib.error) as error:
        raise RuntimeError(f"invalid response for {path}: {error}") from error


def highest_precipitation_probability(hourly, now):
    hours = hourly.get("hours")
    if not isinstance(hours, list) or not hours:
        raise RuntimeError("the response has no hourly forecast")
    current_hour = now.replace(minute=0, second=0, microsecond=0)
    upcoming = []
    for entry in hours:
        ts = entry["forecastTime"]
        # Python 3.9's fromisoformat does not accept a trailing "Z".
        moment = datetime.fromisoformat(ts[:-1] + "+00:00" if ts.endswith(("Z", "z")) else ts)
        if moment.tzinfo is None:
            raise RuntimeError(f"forecastTime has no UTC offset: {ts}")
        utc_moment = moment.astimezone(timezone.utc)
        if utc_moment >= current_hour:
            p = entry["precipitation"]["probability"]
            if not 0 <= p <= 1:
                raise RuntimeError(f"out-of-range precipitation probability: {p}")
            upcoming.append((utc_moment, p))
    if not upcoming:
        raise RuntimeError("the hourly forecast has no hour at or after the current hour")
    upcoming.sort(key=lambda item: item[0])
    return max(p for _, p in upcoming[:FORECAST_HOURS])


def percent(title, fraction):
    return {"title": title, "formattedValue": f"{round(fraction * 100, 1):g}%", "normalizedValue": round(fraction, 4)}


def build_snapshot():
    host, now = api_host(), datetime.now(timezone.utc)
    token, coords = create_token(now), f"{LATITUDE:.2f}/{LONGITUDE:.2f}"
    current = fetch_json(host, f"/weather/v1/current/{coords}", token)
    hourly = fetch_json(host, f"/weather/v1/hourly/{coords}", token, {"hours": str(FORECAST_HOURS + 1)})
    temp = current["temperature"]
    if temp.get("unit") not in (None, "°C"):
        raise RuntimeError(f"temperature reported in {temp['unit']!r} instead of °C")
    humidity = current["humidity"]
    if not 0 <= humidity <= 1:
        raise RuntimeError(f"out-of-range humidity: {humidity}")
    temperature = f"{round(temp['value'])}°C"
    sources = list(dict.fromkeys(
        s.strip() for p in (current, hourly) for s in (p.get("metadata") or {}).get("attributions") or []
        if isinstance(s, str) and s.strip()
    ))
    link = next((s for s in sources if urllib.parse.urlsplit(s).scheme == "https" and urllib.parse.urlsplit(s).netloc), "https://www.qweather.com/")
    metrics = [
        {"title": "Temperature", "formattedValue": temperature},
        percent("Chance of rain", highest_precipitation_probability(hourly, now)),
        percent("Humidity", humidity),
        {"title": "Weather data", "formattedValue": "QWeather", "url": link},
        *([{"title": "Attribution", "formattedValue": "; ".join(sources)}] if sources else []),
    ]
    return {"title": "Weather", "symbol": "cloud.sun.fill", "metricsBarValue": temperature, "metrics": metrics, "lastUpdatedDate": now.strftime("%Y-%m-%dT%H:%M:%SZ")}


def write(snapshot):
    """Write via a temporary file so RunCat Neo never reads a partial snapshot."""
    OUTPUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".runcat-", dir=str(OUTPUT_FILE.parent))
    with os.fdopen(fd, "w", encoding="utf-8") as file:
        json.dump(snapshot, file, ensure_ascii=False)
    os.replace(tmp, OUTPUT_FILE)

def main():
    try:
        write(build_snapshot())
    except Exception as error:
        print(f"update-weather: {error}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())

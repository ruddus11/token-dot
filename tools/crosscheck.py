#!/usr/bin/env python3
"""Independent spot check. Only usage percentages, reset times and status leave the process."""
import datetime as dt
import hashlib
import http.client
import json
from pathlib import Path
import subprocess
import time

HOME = Path.home()
NOW = time.time()


def local(epoch):
    return dt.datetime.fromtimestamp(epoch).strftime("%m-%d %H:%M") if epoch else "unknown"


def claude(second):
    service = "Claude Code-credentials"
    folder = HOME / (".claude-acct2" if second else ".claude")
    if second:
        service += "-" + hashlib.sha256(str(folder).encode()).hexdigest()[:8]
    result = subprocess.run(["/usr/bin/security", "find-generic-password", "-s", service, "-w"],
                            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=5)
    if result.returncode == 44:
        raw = (folder / ".credentials.json").read_bytes()
    elif result.returncode:
        return "Keychain unavailable"
    else:
        raw = result.stdout
    credential = json.loads(raw).get("claudeAiOauth") or {}
    if not credential.get("accessToken"):
        return "logged out"
    if credential.get("expiresAt", 0) <= NOW * 1000:
        return "expired or missing expiry"
    conn = http.client.HTTPSConnection("api.anthropic.com", timeout=10)
    try:
        conn.request("GET", "/api/oauth/usage", headers={
            "Authorization": "Bearer " + credential["accessToken"],
            "anthropic-beta": "oauth-2025-04-20",
        })
        response = conn.getresponse()
        if response.status != 200:
            return f"HTTP {response.status}"
        data = json.loads(response.read())
    finally:
        conn.close()
    summary = []
    for name in ("five_hour", "seven_day"):
        item = data.get(name) or {}
        if not isinstance(item.get("utilization"), (int, float)):
            summary.append(f"{name} unavailable")
            continue
        reset = item.get("resets_at")
        moment = dt.datetime.fromisoformat(reset.replace("Z", "+00:00")).timestamp() if reset else None
        summary.append(f"{name} {item['utilization']}% {local(moment)}")
    return ", ".join(summary)


def codex(folder):
    # Independent forward pass over the full contents of recently modified files.
    files = list((HOME / folder / "sessions").rglob("*.jsonl"))
    latest = 0
    summary = []
    for file in sorted(files, key=lambda path: path.stat().st_mtime, reverse=True):
        if latest and file.stat().st_mtime < latest - 60:
            break
        with file.open("rb") as lines:
            for line in lines:
                if b'"rate_limits"' not in line or b'"token_count"' not in line:
                    continue
                try:
                    event = json.loads(line)
                except (ValueError, UnicodeError):
                    continue
                payload = event.get("payload") or {}
                if event.get("type") != "event_msg" or payload.get("type") != "token_count":
                    continue
                rates = payload.get("rate_limits") or {}
                if rates.get("limit_id") not in (None, "codex"):
                    continue
                stamp = dt.datetime.fromisoformat(event["timestamp"].replace("Z", "+00:00")).timestamp()
                if stamp <= latest:
                    continue
                values = []
                for key in ("primary", "secondary"):
                    item = rates.get(key) or {}
                    minutes, used = item.get("window_minutes"), item.get("used_percent")
                    if isinstance(minutes, int) and isinstance(used, (float, int)):
                        values.append(f"{minutes}m {used}% {local(item.get('resets_at'))}")
                if values:
                    latest, summary = stamp, values
    return ", ".join(summary) or "no windows"


def gemini():
    profile = ('(version 1)(allow default)(deny lsopen)'
               '(deny process-exec (literal "/usr/bin/open") (literal "/usr/bin/osascript"))')
    result = subprocess.run(["/usr/bin/sandbox-exec", "-p", profile, str(HOME / ".local/bin/agy"), "usage", "--json"],
                            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=30)
    if result.returncode:
        return f"agy usage failed (exit {result.returncode})"
    summary = []
    for group in json.loads(result.stdout)["command"]["data"]["groups"]:
        if group.get("name") != "Gemini Models":
            continue
        for bucket in group.get("buckets") or []:
            used = round((1 - bucket["remaining_fraction"]) * 100, 2)
            reset = bucket.get("reset_time")
            moment = dt.datetime.fromisoformat(reset.replace("Z", "+00:00")).timestamp() if reset else None
            summary.append(f"{bucket.get('window')} {used}% {local(moment)}")
    return ", ".join(summary) or "no Gemini quota"


if __name__ == "__main__":
    print(dt.datetime.now().astimezone().isoformat(timespec="seconds"))
    for account, check in [("claude", lambda: claude(False)), ("claude2", lambda: claude(True)),
                           ("codex", lambda: codex(".codex")), ("codex2", lambda: codex(".codex2")),
                           ("gemini", gemini)]:
        try:
            print(account, check())
        except Exception as error:
            print(account, type(error).__name__)
    grok = json.loads((HOME / "Library/Application Support/TokenDot/grok.json").read_bytes())
    print("grok", f"weekly {grok['weekly_used_percent']}% resets {grok['weekly_resets_at']} updated {grok['updated_at']}")

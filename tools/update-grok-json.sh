#!/bin/sh
# Writes the grok.json that TokenDot reads. See tools/GROK.md. Needs python3.
set -eu
exec python3 -I - "$@" <<'PY'
import json, os, re, subprocess, sys, tempfile
from datetime import datetime

USAGE = "usage: tools/update-grok-json.sh <weekly_used_percent> <weekly_resets_at> [plan] [source]"

def fail(message):
    sys.exit(f"update-grok-json: {message}\n{USAGE}")

args = sys.argv[1:]
if not 2 <= len(args) <= 4:
    fail("expected 2 to 4 arguments")
percent_text, reset_text = args[:2]
plan = args[2] if len(args) > 2 else "Grok"
source = args[3] if len(args) > 3 else "manual"

if not re.fullmatch(r"[0-9]+(\.[0-9]+)?", percent_text) or float(percent_text) > 100:
    fail("weekly_used_percent must be a number from 0 to 100")
percent = float(percent_text) if "." in percent_text else int(percent_text)

match = re.fullmatch(r"([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})"
                     r"(Z|[+-](?:[01][0-9]|2[0-3]):?[0-5][0-9])", reset_text)
if not match:
    fail("weekly_resets_at must be ISO 8601 with seconds and an offset, e.g. 2030-01-22T09:00:00+09:00")
offset = "+00:00" if match[2] == "Z" else match[2][:3] + ":" + match[2][-2:]
resets_at = match[1] + offset
try:
    datetime.fromisoformat(resets_at)
except ValueError:
    fail("weekly_resets_at is not a real date or time")

if not plan.strip() or not source.strip():
    fail("plan and source must not be empty")

# Same lookup as the app: environment, then app preference; empty means the default.
key = "TOKENDOT_GROK_FILE"
path = os.environ.get(key)
if path is None:
    read = subprocess.run(["/usr/bin/defaults", "read", "local.tokendot.app", key],
                          capture_output=True, text=True)
    path = read.stdout if read.returncode == 0 else ""
path = path.strip() or "~/Library/Application Support/TokenDot/grok.json"
home = os.environ.get("HOME") or os.path.expanduser("~")
if path == "~" or path.startswith("~/"):
    path = home + path[1:]
if not os.path.isabs(path):
    path = os.path.join(home, path)

snapshot = {
    "weekly_used_percent": percent,
    "weekly_resets_at": resets_at,
    "updated_at": datetime.now().astimezone().isoformat(timespec="seconds"),
    "plan": plan,
    "source": source,
}
folder = os.path.dirname(path)
temp = None
try:
    os.makedirs(folder, exist_ok=True)
    # Same folder as the target, so os.replace is an atomic rename.
    fd, temp = tempfile.mkstemp(dir=folder, prefix=".grok.", suffix=".tmp")
    with os.fdopen(fd, "w", encoding="utf-8") as out:
        json.dump(snapshot, out, ensure_ascii=False, indent=2)
        out.write("\n")
        out.flush()
        os.fsync(out.fileno())
    os.replace(temp, path)
    temp = None
except (OSError, UnicodeError) as error:
    fail(f"could not write the file ({type(error).__name__})")
finally:
    if temp is not None:
        os.unlink(temp)
print(f"wrote {path}")
PY

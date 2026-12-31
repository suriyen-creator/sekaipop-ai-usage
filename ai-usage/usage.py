#!/usr/bin/env python3
"""AI plan usage for the SekaiPop `ai-usage` plugin. Prints one JSON object on stdout.

  usage.py [--no-claude] [--no-codex] [--no-agy] [--claude-ttl SECONDS]

Codex:  the account's current limits, asked from the installed Codex CLI (`codex app-server`,
        account/rateLimits/read), so use on the web or another machine counts too. Codex does
        the network request with its own login; this script never reads the token. Cached in
        ~/.cache/sekaipop-ai-usage/codex.json for 60 seconds. If that fails, the newest of the
        cached answer and the last `rate_limits` in ~/.codex/sessions/**.jsonl.
Claude: the plan usage Claude Code's /usage shows, from api.anthropic.com/api/oauth/usage
        with the login Claude Code keeps in ~/.claude/.credentials.json. The token is only
        sent to Anthropic and never written anywhere. The answer is cached in
        ~/.cache/sekaipop-ai-usage/claude.json for --claude-ttl seconds (default 300), so the
        bar never asks more often than that.
Gemini: the quota agy (Antigravity CLI) hands its status line command, which
        agy-statusline.sh saves to ~/.cache/sekaipop-ai-usage/agy-status.json (email removed).
        No network. Updates while agy is open.

Output: {"providers": [{"id", "name", "short", "plan", "ok", "error", "updated", "windows":
        [{"label", "pct", "resets"}]}], "now"}   (times are unix seconds, pct 0-100 or null)
"""
import json
import os
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request

HOME = os.path.expanduser("~")
CACHE_DIR = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.join(HOME, ".cache")), "sekaipop-ai-usage")
NOW = time.time()
CODEX_TTL = 60


def window_label(minutes):
    if not minutes:
        return "?"
    if minutes % 10080 == 0:
        return "%dw" % (minutes // 10080) if minutes != 10080 else "7d"
    if minutes % 1440 == 0:
        return "%dd" % (minutes // 1440)
    if minutes % 60 == 0:
        return "%dh" % (minutes // 60)
    return "%dm" % minutes


# ---------------------------------------------------------------- Codex

def newest_codex_files(root, limit=6):
    """Newest session files, walking the YYYY/MM/DD folders from the end (cheap: no full scan)."""
    out = []

    def walk(path, depth):
        try:
            names = sorted(os.listdir(path), reverse=True)
        except OSError:
            return
        if depth == 3:
            files = [os.path.join(path, n) for n in names if n.endswith(".jsonl")]
            files.sort(key=lambda f: os.path.getmtime(f), reverse=True)
            out.extend(files)
            return
        for n in names:
            if len(out) >= limit:
                return
            walk(os.path.join(path, n), depth + 1)

    walk(root, 0)
    out.sort(key=lambda f: os.path.getmtime(f), reverse=True)
    return out[:limit]


def last_rate_limits(path, chunk=262144):
    """The last `rate_limits` object in a jsonl file, reading from the end."""
    try:
        size = os.path.getsize(path)
        with open(path, "rb") as fh:
            fh.seek(max(0, size - chunk))
            tail = fh.read().decode("utf-8", "replace")
    except OSError:
        return None
    for line in reversed(tail.splitlines()):
        if '"rate_limits"' not in line:
            continue
        try:
            obj = json.loads(line)
        except ValueError:
            continue
        payload = obj.get("payload", obj)
        rl = payload.get("rate_limits") if isinstance(payload, dict) else None
        if isinstance(rl, dict) and (rl.get("primary") or rl.get("secondary")):
            return rl
    return None


def codex_fetch(timeout=10):
    """The account's current limits, over the Codex CLI's app-server (JSON lines on stdio)."""
    proc = subprocess.Popen(["codex", "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.DEVNULL, cwd=HOME)
    killer = threading.Timer(timeout, proc.kill)
    killer.start()

    def send(msg):
        proc.stdin.write(json.dumps(msg).encode("utf-8") + b"\n")
        proc.stdin.flush()

    try:
        send({"id": 1, "method": "initialize",
              "params": {"clientInfo": {"name": "sekaipop-ai-usage", "version": "1"}}})
        for line in proc.stdout:
            msg = json.loads(line.decode("utf-8"))
            if msg.get("id") not in (1, 2):
                continue
            if "error" in msg:
                raise RuntimeError((msg["error"] or {}).get("message") or "codex app-server error")
            if msg["id"] == 1:
                send({"method": "initialized"})
                send({"id": 2, "method": "account/rateLimits/read"})
                continue
            rl = msg["result"]["rateLimits"]
            windows = []
            for key in ("primary", "secondary"):
                w = rl.get(key)
                if isinstance(w, dict):
                    windows.append({"label": window_label(w.get("windowDurationMins")),
                                    "pct": w.get("usedPercent"), "resets": w.get("resetsAt")})
            if not windows:
                raise RuntimeError("Codex reported no limits")
            return {"plan": rl.get("planType") or "", "windows": windows, "updated": int(NOW)}
        raise RuntimeError("no answer from codex app-server")
    finally:
        killer.cancel()
        proc.kill()
        proc.wait()


def codex_from_logs():
    for f in newest_codex_files(os.path.join(HOME, ".codex", "sessions")):
        rl = last_rate_limits(f)
        if not rl:
            continue
        windows = [{"label": window_label(w.get("window_minutes")), "pct": w.get("used_percent"),
                    "resets": w.get("resets_at")}
                   for w in (rl.get("primary"), rl.get("secondary")) if isinstance(w, dict)]
        return {"plan": rl.get("plan_type") or "", "windows": windows, "updated": int(os.path.getmtime(f))}
    return None


def codex():
    p = {"id": "codex", "name": "Codex", "short": "CX", "plan": "", "ok": False, "error": "", "updated": None, "windows": []}
    cache = os.path.join(CACHE_DIR, "codex.json")
    got = None
    try:
        with open(cache) as fh:
            got = json.load(fh)
    except (OSError, ValueError):
        pass
    if not got or NOW - got.get("updated", 0) >= CODEX_TTL:
        try:
            got = codex_fetch()
            os.makedirs(CACHE_DIR, exist_ok=True)
            tmp = cache + ".tmp"
            with open(tmp, "w") as fh:
                json.dump(got, fh)
            os.replace(tmp, cache)
        except Exception as e:  # not installed, signed out, network down, older Codex...
            p["error"] = "Codex CLI not found" if isinstance(e, FileNotFoundError) else str(e)[:80] or type(e).__name__
            # Keep showing the last good numbers, marked stale by their `updated`.
            old = [g for g in (got, codex_from_logs()) if g]
            got = max(old, key=lambda g: g.get("updated", 0)) if old else None
    if not got:
        return p
    for w in got["windows"]:
        # Saved numbers may be old: a window that has reset since is empty.
        if isinstance(w["resets"], (int, float)) and w["resets"] <= NOW:
            w["pct"], w["resets"] = 0, None
    p.update(plan=got["plan"], windows=got["windows"], updated=got["updated"], ok=True)
    return p


# ---------------------------------------------------------------- Claude

def iso_to_epoch(s):
    if not s:
        return None
    try:
        from datetime import datetime
        return int(datetime.fromisoformat(s.replace("Z", "+00:00")).timestamp())
    except ValueError:
        return None


def claude_fetch():
    cred_path = os.path.join(HOME, ".claude", ".credentials.json")
    with open(cred_path) as fh:
        oauth = json.load(fh).get("claudeAiOauth") or {}
    token = oauth.get("accessToken")
    if not token:
        raise RuntimeError("not signed in to Claude Code")
    exp = oauth.get("expiresAt")
    if isinstance(exp, (int, float)) and exp / 1000 < NOW:
        raise RuntimeError("login expired: open Claude Code once")
    req = urllib.request.Request(
        "https://api.anthropic.com/api/oauth/usage",
        headers={
            "Authorization": "Bearer " + token,
            "anthropic-beta": "oauth-2025-04-20",
            "Accept": "application/json",
            "User-Agent": "sekaipop-ai-usage",
        },
    )
    with urllib.request.urlopen(req, timeout=8) as r:
        data = json.loads(r.read().decode("utf-8"))
    windows = []
    for key, label in (("five_hour", "5h"), ("seven_day", "7d"),
                       ("seven_day_opus", "7d Opus"), ("seven_day_sonnet", "7d Sonnet")):
        w = data.get(key)
        if isinstance(w, dict) and w.get("utilization") is not None:
            windows.append({"label": label, "pct": w.get("utilization"), "resets": iso_to_epoch(w.get("resets_at"))})
    return {"plan": oauth.get("subscriptionType") or "", "windows": windows}


def claude(ttl):
    p = {"id": "claude", "name": "Claude", "short": "CL", "plan": "", "ok": False, "error": "", "updated": None, "windows": []}
    cache = os.path.join(CACHE_DIR, "claude.json")
    cached = None
    try:
        with open(cache) as fh:
            cached = json.load(fh)
    except (OSError, ValueError):
        pass
    if cached and NOW - cached.get("updated", 0) < ttl:
        p.update(plan=cached.get("plan", ""), windows=cached.get("windows", []), updated=cached["updated"], ok=True)
        return p
    try:
        got = claude_fetch()
        p.update(plan=got["plan"], windows=got["windows"], updated=int(NOW), ok=True)
        os.makedirs(CACHE_DIR, exist_ok=True)
        tmp = cache + ".tmp"
        with open(tmp, "w") as fh:
            json.dump({"plan": p["plan"], "windows": p["windows"], "updated": p["updated"]}, fh)
        os.replace(tmp, cache)
    except FileNotFoundError:
        p["error"] = "Claude Code not signed in"
    except urllib.error.HTTPError as e:
        p["error"] = "HTTP %d" % e.code + (" (rate limited)" if e.code == 429 else "")
    except Exception as e:  # network down, bad JSON...
        p["error"] = str(e)[:80] or type(e).__name__
    if not p["ok"] and cached:
        # Keep showing the last good numbers, marked stale by their `updated`.
        p.update(plan=cached.get("plan", ""), windows=cached.get("windows", []), updated=cached.get("updated"), ok=True)
    return p


# ---------------------------------------------------------------- Gemini (agy)

def _num(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def _reset_epoch(v):
    if isinstance(v, (int, float)):
        return int(v / 1000) if v > 1e11 else int(v)
    if isinstance(v, dict) and "seconds" in v:
        return int(_num(v["seconds"]) or 0) or None
    if isinstance(v, str):
        if v.isdigit():
            return _reset_epoch(int(v))
        return iso_to_epoch(v)
    return None


def _buckets(node, out, name=""):
    """Every object that carries a remaining fraction, wherever agy put it."""
    if isinstance(node, dict):
        frac = None
        for k in ("remaining_fraction", "remainingFraction"):
            if k in node:
                frac = _num(node[k])
        label = ""
        for k in ("display_name", "displayName", "model_display_name", "label", "name",
                  "bucket_name", "model", "model_id", "bucket_id"):
            if isinstance(node.get(k), str) and node[k]:
                label = node[k]
                break
        if frac is not None:
            reset = None
            for k in ("reset_time", "resetTime", "resets_at", "reset_at"):
                if k in node:
                    reset = _reset_epoch(node[k])
            out.append({"label": label or name or "quota", "pct": round(max(0.0, min(1.0, 1 - frac)) * 100, 1),
                        "resets": reset})
        for k, v in node.items():
            _buckets(v, out, label or (k if isinstance(v, dict) else name))
    elif isinstance(node, list):
        for v in node:
            _buckets(v, out, name)


def agy():
    p = {"id": "agy", "name": "Gemini", "short": "GM", "plan": "agy", "ok": False, "error": "",
         "updated": None, "windows": []}
    path = os.path.join(CACHE_DIR, "agy-status.json")
    try:
        p["updated"] = int(os.path.getmtime(path))
        with open(path) as fh:
            data = json.load(fh)
    except FileNotFoundError:
        p["error"] = "open agy once to read its quota"
        return p
    except ValueError:
        p["error"] = "agy status line is not JSON"
        return p
    found = []
    _buckets(data, found)
    seen, windows = set(), []
    for w in found:
        if w["label"] in seen:
            continue
        seen.add(w["label"])
        if isinstance(w["resets"], int) and w["resets"] <= NOW:
            w["pct"], w["resets"] = 0, None
        windows.append(w)
    names = {"gemini-5h": "5h", "gemini-weekly": "7d"}
    for w in windows:
        w["label"] = names.get(w["label"], w["label"])
    if isinstance(data.get("plan_tier"), str):
        p["plan"] = data["plan_tier"]
    p["windows"] = windows[:6]
    p["ok"] = bool(windows)
    if not windows:
        p["error"] = "no quota in agy's status line yet"
    return p


def main(argv):
    ttl = 300
    if "--claude-ttl" in argv:
        try:
            ttl = max(60, int(argv[argv.index("--claude-ttl") + 1]))
        except (IndexError, ValueError):
            pass
    out = []
    if "--no-claude" not in argv:
        out.append(claude(ttl))
    if "--no-codex" not in argv:
        out.append(codex())
    if "--no-agy" not in argv:
        out.append(agy())
    json.dump({"providers": out, "now": int(NOW)}, sys.stdout)


if __name__ == "__main__":
    main(sys.argv[1:])

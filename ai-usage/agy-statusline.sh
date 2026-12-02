#!/bin/sh
# agy (Antigravity CLI) statusLine command: keeps the JSON agy hands it (model, quota) for
# the SekaiPop ai-usage plugin, and prints nothing, so agy's own status line shows as usual
# (stack_with_default). No network, no tokens. The account's email is dropped before saving.
d="${XDG_CACHE_HOME:-$HOME/.cache}/sekaipop-ai-usage"
mkdir -p "$d"
umask 077
sed -E 's/"email"[[:space:]]*:[[:space:]]*"[^"]*"[[:space:]]*,?//g' > "$d/agy-status.json.tmp" \
    && mv -f "$d/agy-status.json.tmp" "$d/agy-status.json"

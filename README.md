# sekaipop-ai-usage

A [SekaiPop](https://github.com/Blapples/SekaiPop) plugin that shows how much of each AI plan's limits you have used: **Claude**, **Codex** and **Gemini (via agy)**. It shows the percent used in every limit window (5 h, 7 d) and when that window resets.

It has three parts:

- **Bar entry**: one number per provider, `CL 27  CX 64  GM 3`. A number turns the warning colour at 80 % or more.
- **Popup** (click the entry): per provider a section tab, a judgement stamp (CHILL, STEADY, BUSY, HEAVY or MAXED), and one slanted gauge per window.
- **Desktop widget**: the same list as a card.

<p align="center"><img src="docs/desktop.png" alt="Bar entry, popup and desktop widget" width="300"></p>

| Bar entry | Popup | Desktop widget |
|:---:|:---:|:---:|
| <img src="docs/bar.png" alt="Bar entry" width="230"> | <img src="docs/popup.png" alt="Popup" width="260"> | <img src="docs/widget.png" alt="Desktop widget" width="260"> |

It is lightweight: one small Python script (standard library only) runs every few minutes, and only while the bar entry, popup or widget is shown.

## Where the numbers come from

| Provider | Source | Network |
|---|---|---|
| Claude | The plan usage Claude Code's `/usage` shows (`api.anthropic.com/api/oauth/usage`), with the login Claude Code keeps in `~/.claude/.credentials.json`. The token is sent only to Anthropic and never written anywhere. Answers are cached (5 min by default) because the endpoint rate-limits. | yes |
| Codex | The account's current limits, asked from the installed Codex CLI (`codex app-server`), so use on the web or another machine counts too. Codex makes the request with its own login; the plugin never reads the token. Answers are cached for 60 s. If Codex cannot answer, the plugin shows the last numbers it has: its cached answer or the newest `rate_limits` in `~/.codex/sessions`. | yes |
| Gemini | The quota that [agy](https://antigravity.google) passes to its status-line command. `agy-statusline.sh` saves it with your email removed. It updates while agy is open. | no |

Each provider can be turned off in the plugin's settings.

## Install

**From SekaiPop:** go to Settings → About / Update → Get plugins → From a URL, and enter `suriyen-creator/sekaipop-ai-usage`.

**Or from the command line:**

```sh
qs -c sekaipop ipc call plugins install suriyen-creator/sekaipop-ai-usage
qs -c sekaipop ipc call plugins bar ai-usage on
```

Needs `python3` (3.8 or later).

### Gemini (agy): one extra step

agy only gives the quota to a status-line command. Add this to `~/.gemini/antigravity-cli/settings.json`:

```json
"statusLine": {
  "type": "command",
  "command": "~/.config/sekaipop/plugins/ai-usage/agy-statusline.sh",
  "stack_with_default": true
}
```

The command prints nothing, so agy's own status line stays as it is. Open agy once afterwards and the Gemini rows fill in. If `~` is not expanded on your setup, use the full path.

## Settings

| Setting | Default | |
|---|---|---|
| Claude / Codex / Gemini (agy) | on | show each provider |
| Bar alone checks every | 5 min | how often it checks when only the bar entry is shown |
| Popup / widget checks every | 60 s | how often it checks while the popup or widget is open |
| Ask Anthropic at most every | 5 min | how long Claude answers are cached |
| Bar number | Highest window | or the 5 h window |
| Popup size / Widget size | 100 % | 70–160 % and 60–200 %; **Ctrl + scroll** on either one also resizes it |

## Running the script by hand

```sh
python3 ai-usage/usage.py [--no-claude] [--no-codex] [--no-agy] [--claude-ttl SECONDS]
```

It prints JSON:

```
{"providers":[{"id","name","short","plan","ok","error","updated","windows":[{"label","pct","resets"}]}],"now"}
```

## Notes

- The Claude usage endpoint is not a documented public API. It is what Claude Code itself uses, and it may change.
- Like every SekaiPop plugin, this one runs with the shell's full rights. Read the code before you install it.

## License

MIT

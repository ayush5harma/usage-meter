# Usage Meter

```text
                 .-----------.
              .-'   5h   7d   '-.
            .'    .----. .----.  '.
           /     /  ||  V  ||  \   \
          ;     |   ||     ||   |   ;
          |      \  ||  o  ||  /    |
          |       '----| |----'     |
          ;          __| |__        ;
           \       .'       '.     /
            '.    |  usage  |   .'
              '-._'---------'_.-'
                local gauges for local CLI limits
```

Usage Meter is a native macOS menu-bar app that shows the quota windows reported by Claude Code, Codex, and Antigravity (`agy`). The menu bar has a short-window and a weekly gauge per tool; the dropdown lists each reported limit with its reset time, source, and data age.

<p align="center">
  <img src="docs/menu-bar/usage-meter-preview.png" width="504" alt="Usage Meter menu-bar gauges for Claude, Codex, and Antigravity">
</p>

The image above is rendered from fixed example percentages with the app's own menu-bar drawing code. It contains no account data.

```mermaid
flowchart LR
  Claude[Claude Code config, Keychain, usage endpoint] --> Collector
  Codex[codex app-server] --> Collector
  AgY[agy status-line bridge] --> Cache[~/.cache/usage-meter]
  Collector <--> Cache
  Collector -->|JSON| App[Menu-bar app]
  Cache -->|history graph| App
```

## Features

- Three gauges (Claude, Codex, Agy), each a short-window bar above a weekly bar. A missing reading is drawn as a dash, not as zero.
- A percentage and time to reset for every limit, and the source and age of each tool's reading.
- Stale readings and collector failures are marked.
- With several Claude Code identities, shows the one with the newest live session, and graphs that section's usage history.

## Install

Requirements: macOS 14 or later and the Xcode Command Line Tools, which provide `swiftc` and `python3`. A tool's gauges fill in once that tool is signed in.

```sh
xcode-select --install
git clone https://github.com/ayush5harma/usage-meter.git
cd usage-meter
bash install.sh
```

The installer builds `Usage Meter.app` into `/Applications` (with a `Claude Meter.app` alias for its former name), copies the collector to `~/.local/bin/usage-meter-stats`, and loads the launchd agent `com.ayushsharma.usage-meter`. The agent starts the app at login and restarts it whenever it exits, including after Quit. No `sudo` is required. If `/Applications` is not writable for your account:

```sh
APP_DIR="$HOME/Applications" bash install.sh
```

Antigravity quota also needs a one-time [status-line setup](docs/reference.md#antigravity-setup).

To uninstall (pass the same `APP_DIR` if you set one):

```sh
bash uninstall.sh
bash uninstall.sh --purge # also removes the local usage cache and history
```

If another tool manages the LaunchAgent (its plist is a link or read-only), the script says so and changes nothing.

An Antigravity bridge and `agy` setting that you added by hand stay in place.

## What it reads and sends

| Tool | Reads | Sends over the network |
| --- | --- | --- |
| Claude Code | `.claude.json` (account email, cached usage) and `sessions/*.json` for `~/.claude`, `~/.claude-*`, and `CLAUDE_CONFIG_DIR`; the default identity's file is `~/.claude.json`. The matching `Claude Code-credentials` Keychain item | `GET https://api.anthropic.com/api/oauth/usage` with that OAuth token |
| Codex | Whether `~/.codex/auth.json` exists (never opened), the top-level `model` in `~/.codex/config.toml`, and `codex app-server` answers (`account/read`, `account/rateLimits/read`, `model/list`) | `codex app-server` contacts OpenAI itself, with Codex's own sign-in |
| Antigravity | `~/.cache/usage-meter/agy-quota.json`, which the bridge writes from what `agy` pipes to it | Nothing |

The collector also uses `pgrep` to see whether `claude` or `codex` is running, which sets how often it refreshes. It makes no model requests, sends no telemetry, and does not edit CLI configuration. The app itself uses neither the network nor Keychain: it runs the collector and reads the history file.

The cache in `~/.cache/usage-meter` holds usage responses, account emails, plan and model names, reset times, up to 2,000 rows of history, and the agent's error log. Files with account data or history have mode `0600`. No OAuth token is written to it. Requests are rate-limited and failures back off.

See the [technical reference](docs/reference.md) for identity selection, environment variables, and the collector JSON contract.

## Build and verify

```sh
APP_DIR=/tmp/usage-meter-preview bash build.sh --force
bash test/codex-fixtures/run-all.sh
bash test/agy-statusline/run-all.sh
swift test/contrast/contrast.swift
```

`build.sh` produces an ad-hoc signed application bundle and fetches no dependencies. The fixture checks run without live accounts and need `jq` and `rg`. The contrast check measures a copy of the app's gauge color rules.

## Documentation

- [Design notes](docs/design.md)
- [Accessibility and contrast](docs/contrast.md)
- [Technical reference](docs/reference.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Security policy](SECURITY.md)

## Contributing

Issues and pull requests are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md); it covers local checks, fixture-based development, and the project's privacy expectations. The [code of conduct](CODE_OF_CONDUCT.md) applies.

## License

[MIT](LICENSE)

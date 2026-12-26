# Architecture

Usage Meter separates collection from presentation. A small local collector
normalizes available usage information and prints it as JSON. The AppKit
menu-bar app runs the collector every 30 seconds and draws what it prints.

```mermaid
flowchart LR
  Claude[Claude config, Keychain, usage endpoint] --> Collector
  Codex[Local Codex server] --> Collector
  AgY[agy status-line payload] --> Bridge[agy-usage-statusline]
  Bridge --> Cache[~/.cache/usage-meter]
  Collector <--> Cache
  Collector -->|JSON| App[Usage Meter AppKit UI]
  Cache -->|history graph| App
```

## Trust boundaries

The app runs the collector and reads only the usage history from the cache; it
does not access the network or Keychain itself.
The collector may retrieve a Claude OAuth credential through macOS Keychain and
refresh usage using Claude's usage endpoint. For Codex it asks the local
`codex app-server`, which contacts OpenAI with Codex's own sign-in. agy
contributes its documented status-line data.

The cache is private and can contain an account email, quota percentages,
reset times, sources, and a short history. It never stores OAuth tokens.
Freshness and source labels are part of the UI contract so cached data is not
presented as live data.

## File map

| Path | Responsibility |
| --- | --- |
| `bin/usage-meter-stats` | collector and normalized JSON contract |
| `Sources/main.swift` | AppKit menu-bar interface and gauges |
| `bin/agy-usage-statusline` | Antigravity status-line integration |
| `launchd/` | per-user launch agent that keeps the app running |
| `test/` | offline provider fixtures and rendering checks |

See [reference.md](reference.md) for identity selection, cache retention, and
environment variables.

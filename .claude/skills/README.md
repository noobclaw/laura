# Project skills

| Skill | Source | Purpose |
|---|---|---|
| `tool-app-factory/` | ours | noobclaw tool-app making rules: idea gate → factory G0–G8 → TestFlight → ASO → release. **Start here.** |
| `app-store/` `apple-intelligence/` `core-ml/` `design/` `foundation/` `generators/` `growth/` `ios/` `legal/` `macos/` `mapkit/` `monetization/` `performance/` `product/` `release-review/` `security/` `shared/` `_shared/` `swift/` `swiftdata/` `swiftui/` `testing/` `visionos/` `watchos/` | [rshankras/claude-code-apple-skills](https://github.com/rshankras/claude-code-apple-skills) @ f958982, MIT (see `APPLE-SKILLS-LICENSE`) | General Apple-platform engineering guidance |

When the two disagree, `tool-app-factory` wins (it encodes our product rules and past incidents).
To update the Apple skills: re-clone upstream and copy `skills/*` over these folders.

## Game development skills (added 2026-12-04)

- **Claude Code Game Studios** (Donchitos/Claude-Code-Game-Studios, MIT, license in `.claude/CCGS-LICENSE`):
  78 skills in `.claude/skills/`, 49 studio agents in `.claude/agents/` (game designer, level designer,
  narrative, systems/economy, art director, QA and more), plus their templates in `.claude/docs/`,
  path rules in `.claude/rules/`, engine and genre references in `.claude/engines/` and `.claude/genres/`.
  The upstream hooks, `settings.json` and status line were NOT installed, so this repo's behaviour is unchanged.
- **Awesome Gamedev Agent Skills** (gamedev-skills/awesome-gamedev-agent-skills, Apache-2.0, license and notice in
  `.claude/AGAS-LICENSE` / `.claude/AGAS-NOTICE`): 79 skills flattened from `skills/<category>/<name>/` into
  `.claude/skills/<name>/` (disciplines, genres, Godot, Unity, Unreal, web engines, workflows).

Our own rules still win: game work follows `casual-game-production` / `large-game-production` and
`claude-codex-test`; where an imported skill disagrees, those take precedence.

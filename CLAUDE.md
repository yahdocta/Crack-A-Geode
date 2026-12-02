# Crack A Geode — Claude context

Roblox mining game. Players descend a shared mine, click geodes out of the rock, carry them back to their Camp,
where each geode cracks on a timer into a crystal that earns cash + passive Mine Skill. Mine Skill (⛏️ number)
gates deeper zones. Cave collapses are the threat. Inspired by the "steal an egg" genre loop, but with its own
identity — never copy another game's names, art, UI layouts or levels.

- Game design (source of truth for decisions): [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md)
- Art style: [docs/ART_STYLE.md](docs/ART_STYLE.md)
- Roadmap, milestone status and blockers: [docs/ROADMAP.md](docs/ROADMAP.md) — keep the Status column updated
- Feature workflow: `.claude/skills/feature-workflow/SKILL.md` (invoke for every feature/issue). Main Claude acts
  as **manager**: grills, splits, then delegates each slice to an `implementer` agent + its own `reviewer` agent,
  with one `merger` agent at the end. The manager does not write feature code itself.
- Asset pipeline: `.claude/skills/lowpoly-asset/SKILL.md`

## Tooling
- Rojo 7.7.1 via Rokit (`rokit.toml`). Binaries live in `~/.rokit/bin` — that folder is NOT on PATH in Claude's
  shell, so call `~/.rokit/bin/rojo.exe`, `~/.rokit/bin/selene.exe`, `~/.rokit/bin/stylua.exe` directly.
- `rojo serve` → Studio Rojo plugin connects to localhost:34872.
- Lint: `~/.rokit/bin/selene.exe src` · Format: `~/.rokit/bin/stylua.exe src`
- MCP: Roblox Studio MCP (place must be open in Studio). Blender MCP: not yet installed.

## Code layout (Rojo)
| Repo path | Roblox location |
|---|---|
| `src/server` | ServerScriptService.Server |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client |
| `src/shared` | ReplicatedStorage.Shared |

Workspace geometry (mine, camps, lighting) lives in the place file, NOT in Rojo. Build/modify it through the Studio
MCP and describe what was built in the PR/merge notes, since git can't diff it.

## Conventions
- Luau, `--!strict` at the top of every script/module.
- Server-authoritative: client only sends intents (e.g. "hit node", "hit geode"); server validates distance,
  cooldowns and Mine Skill, and owns all currency/stat changes.
- All tuning numbers (costs, timers, rarity weights, zone requirements) live in config modules under
  `src/shared/Config/`, never hard-coded in logic.
- Remotes are declared in one shared module; no ad-hoc RemoteEvent creation.
- Monetization: product/pass IDs only in config; handle `ProcessReceipt` idempotently.

## Git
- Branches: `feature/<kebab-name>` off `dev` → merge into `dev` → `dev` into `main` only at stable milestones,
  with user approval.
- Never commit directly to `main` or `dev`.

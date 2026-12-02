# Crack A Geode — Roadmap

Every feature runs through the feature-workflow skill: grill → split (~150k-token slices) → implementer →
reviewer → merger into `dev`. `dev` → `main` at stable milestones with user approval.

Gameplay first with greybox/placeholder visuals; art comes in M4.

## Milestones

| Milestone | Branch | Scope | Tools | Status |
|---|---|---|---|---|
| **M0 Foundation** | `feature/core-framework` | ProfileStore persistence, Remotes module, config modules, FormatNumber, snapshot+delta ClientData, leaderstats, debug cmds (`-data`); Fusion bubbly HUD + window registry (`-hud`) | Code | Done (merged ab372b4) |
| **M1 Core loop** | `feature/world-greybox` | Hub, camps, 3-zone mine, gate walls; stud texture; greybox | Studio MCP | In progress (slice 1 `feature/world-greybox-build`: builder + WorldConfig) |
| | `feature/mine-skill-training` | Training node, node upgrades, walk speed scaling with Mine Skill, zone gate checks | Code | — |
| | `feature/geode-mining` | Shared spawn points, 2-min respawn waves, click mining + chips, carry one geode, weight slowdown | Code + Studio | — |
| | `feature/camp-pedestals` | Place geode, floating crack timer, crystal reveal, cash + ⛏️ income, plot upgrades (6 → 20 pedestals) | Code | — |
| | `feature/collapse` | Per-player escape timer scaled by Mine Skill, client-side rocks/shake, RUN! warning, fling to spawn on fail, reset on exit | Code | — |
| **M2 Progression** | `feature/pickaxe-shop` | Pickaxe shop in hub (Mine Skill multipliers, trail-style tiers) | Code | — |
| | `feature/rebirth` | Reset all but game passes, stacking cash multiplier | Code | — |
| | `feature/index-sell` | Index with discovery rewards, Equip Best, sell stand | Code | — |
| | `feature/offline-group-rewards` | Capped offline earnings, group reward chest, Secret-find chat announcement | Code | — |
| **M3 Monetization** | `feature/monetization` | Passes: 2x Cash, 2x Mine Skill, VIP, Auto-Train, Extra Pedestals, Faster Crack. Products: Cash packs, Instant Crack, Crack All, Luck Boost. Idempotent ProcessReceipt | Code + Open Cloud | — |
| **M4 Art & juice** | `feature/geode-models` | 12 zone geodes (4 per zone by rarity band) + crystals, Blender low poly | Blender + Studio | — |
| | `feature/pickaxe-models` | Pickaxe tier models | Blender + Studio | — |
| | `feature/ui-polish` | Poppy/bubbly UI pass, tweens, popups, SFX | Studio | — |

## Blockers
- [x] **Publish the place** — published as "Crack A Geode" (placeId 80824331054548).
- [x] **Experience Settings → Security → Enable Studio Access to API Services** (newer Studio calls Game Settings "Experience Settings").
- [ ] **Open Cloud API key** — needed for M3 products/passes and M4 asset uploads.
- [ ] **Blender MCP** — install add-on + add server to Claude Code MCP config (before M4).

## Session notes
- Rojo: `~/.rokit/bin/rojo.exe serve` → Studio Rojo plugin, localhost:34872.
- Workspace geometry lives in the place file, not git — describe Studio changes in merge notes.
- After cloning / changing `wally.toml`: `~/.rokit/bin/wally.exe install`.
- Rojo serve can crash when branches are switched under it (files vanish) — just restart it.
- Carry-forward from M0 reviews: the first slice that earns cash must also increment `Stats.TotalCashEarned`;
  key collections (pedestals, crystals, inventories) by string IDs (Path segments are strings only);
  `UITheme.PopupJitter` must be whole numbers; on phones an open window covers some side buttons.
- Next step: run feature-workflow on `feature/world-greybox` (M1).

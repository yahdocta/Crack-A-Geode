# Crack A Geode — Game Design

Status: pre-production. Decisions below are locked unless marked **OPEN**.
Genre reference: "steal an egg"-style carry-back loop (see Genre notes at bottom). Own identity, no copying.

## Core loop
1. Spawn at your **Camp** (personal plot near the mine entrance).
2. Descend into the **shared mine** (one mine per server, all players).
3. Find a geode in the rock; **click repeatedly** to mine it (rock chips fly off each hit).
   Clicks required scale **up with rarity** and **down with Mine Skill**.
4. The moment the geode comes free, **your personal collapse starts** (see Collapse).
5. **Carry one geode at a time** back to camp. Heavier/rarer geodes slow your walk speed.
6. Place it on a pedestal: a **floating text timer** counts down, then it cracks open revealing a crystal.
7. Crystals sit in camp and generate **cash/sec** and **passive Mine Skill/sec**.
8. Spend cash on Mine Skill multipliers (pickaxes), training upgrades and plot upgrades.
9. Mine Skill unlocks deeper zones → rarer geodes → bigger numbers.

## Currencies
- **Cash ($):** from crystals (per second). Spent on pickaxes, training node upgrades, plot upgrades.
- **Mine Skill (⛏️ + number):** from training node hits + crystal passive income. Gates zones, reduces clicks.
  Huge-number scale (thousands → millions → billions), abbreviated (1.2K, 3.4M, 5.6B, T, Qa...).

## Mine Skill training (treadmill equivalent)
- A **training node** at camp: hit it over and over, each hit = +Mine Skill × multipliers.
- Node can be upgraded with cash (more skill per hit), separate from pickaxes.

## Pickaxes (trail equivalent)
- Bought with cash in a Pickaxe Shop; equip one at a time. Each = a **Mine Skill multiplier** + distinct look.
- Low-poly Blender models, escalating rarity / flashiness. Count and price curve: **OPEN** (genre: ~11 tiers,
  $500 → $100T, multipliers x2 → x10K).

## Geodes & rarity
| Tier | Color (CS-style) | Hex |
|---|---|---|
| Common | grey-blue | #B0C3D9 |
| Uncommon | light blue | #5E98D9 |
| Rare | blue | #4B69FF |
| Epic | purple | #8847FF |
| Legendary | pink | #D32CE6 |
| Mythic | red | #EB4B4B |
| Secret | gold | #E4AE39 |

- Secret geodes are ultra-rare; finding one is announced in server chat.

- **Each zone has 3–4 custom geode models**, assigned by rarity band; crystal interior uses rarity color.
  Draft bands: model A = Common/Uncommon, B = Rare/Epic, C = Legendary/Mythic, D = Secret (v1: 12 models).
- Crack timers (may retune later): Common 1m · Uncommon 3m · Rare 10m · Epic 30m · Legendary 1h · Mythic 3h ·
  Secret: **OPEN** (draft 6h).

## Camp / plot
- Starts with **6 pedestals**. **Plot upgrades** (cash) add pedestals, up to **20**.
- Contains: pedestals, training node. Shops live in the **central hub** at spawn.

## Zones (v1 = 3)
| # | Zone (working name) | Gate |
|---|---|---|
| 1 | Quarry | none |
| 2 | Copper Tunnels | ⛏️ 10,000 |
| 3 | Crystal Caverns | ⛏️ 100,000 |
Gate = barrier wall showing the required ⛏️ value; pickaxe bounces off if too low.
Later: Magma Depths, Frozen Hollow, The Core.

## World layout (decided in world-greybox grill)
- **8 players per server → 8 camps.** Central **Hub** (neutral spawn, shop/feature stands: Pickaxes, Sell, Rebirth,
  Index, Group Chest) with the 8 camps in a **ring** around it (all camps roughly equidistant from the mine).
- **Mine entrance** = an open pit in the middle of the hub under a big "⛏️ MINE" arch; a ramp leads **down** into
  Zone 1. Zones chain deeper: Quarry → gate ⛏️10,000 → Copper Tunnels → gate ⛏️100,000 → Crystal Caverns.
  Caverns/tunnels are wide enough to pass other players, with **side pockets** where geode spawns sit.
- **Run length** (base walk speed 16 studs/s) from the deepest spot of a zone back to a camp: Zone 1 ~15 s
  (~240 studs), Zone 2 ~30 s (~480), Zone 3 ~45 s (~720), ±15%.
- Geode spawn points per zone: 8 / 10 / 12.
- Greybox built from anchored **Parts** (chunky blocks/wedges, no Terrain). Built surfaces (hub plaza, camp plots,
  pedestals, gate frames) use the Roblox **stud** surface; cave rock uses the zone palettes from ART_STYLE with zone
  lighting (Quarry lanterns, copper/teal ore glow, neon crystal clusters). Hub and camps stay bright and readable.
- Each camp: plot with 20 pedestal slots (6 active by default), a training-node spot, a camp spawn pad and an owner
  sign. Gates are solid translucent barriers for now (per-player passing comes with mine-skill-training).
- Reproducible from git: `studio/WorldBuilder.luau` builds `Workspace.World`; numbers and the tag/attribute
  contract live in `src/shared/Config/WorldConfig.luau`.

## Threat: per-player collapse
- Player vs mine only — **no PvP stealing**.
- Mining a geode free **starts a collapse for that player only** (server timer; falling rocks/shake rendered on
  that player's client). Escape the mine before it ends.
- **Escape time scales with Mine Skill** relative to the zone (like the genre's Speed vs biome threshold): barely
  meeting a zone's gate = tight escape; well above it = comfortable. Heavier geodes slow you, so rarer = riskier.
- Fail → lose the geode, get **flung out of the mine back to spawn**.
- Collapse resets once the player exits the mine.

## Movement
- **Walk speed scales with Mine Skill** (diminishing curve with a cap) so long runs back stay fun.
- Carried geode applies a weight slowdown by rarity.

## Geode spawns
- **Shared**: all players race for the same geodes at fixed spawn points.
- **Respawn in waves every 2 minutes** (all empty spawn points refill; rarity rolled per point, weighted by zone).
- Wave countdown visible in the HUD / at the mine entrance.

## Rebirth
- Resets **everything except game passes** (cash, Mine Skill, crystals, pickaxes, plot upgrades).
- Grants a permanent, stacking **cash multiplier**. Cost curve / multiplier: **OPEN**.

## Monetization (approved set)
- Game passes: **2x Cash**, **2x Mine Skill**, **VIP**, **Auto-Train**, **Extra Pedestals**, **Faster Crack**.
- Dev products: **Cash packs**, **Instant Crack** (one geode), **Crack All**, **Luck Boost** (timed).
- Genre price reference: 2x passes ~399–467 R$, instant hatch ~9 R$, skip-all ~160 R$.

## UI
- Very poppy and bubbly: big rounded buttons, thick outlines, bouncy tweens, bright saturated colors.
- HUD: Cash, Mine Skill (⛏️ + number), Rebirth, Shop, Pickaxes, Index (if added).
- Collapse warning: big "RUN!" style prompt + countdown while carrying.

## Tech stack (decided in core-framework grill)
- **Persistence:** ProfileStore (MadStudioRoblox, Wally `lm-loleris/profilestore`), session-locked profiles,
  template reconcile on load. Studio without DataStore access falls back to ProfileStore's mock store (no saves).
- **UI:** Fusion 0.3 (Wally `elttob/fusion`).
- **Numbers:** plain Luau numbers (doubles) + `Shared.Util.FormatNumber` (K, M, B, T, Qa, Qi, Sx, Sp, Oc, No, Dc…,
  scientific beyond the suffix list). Suffixes in `Config/Numbers`.
- **Networking:** plain RemoteEvents/RemoteFunctions declared only in `Shared.Remotes` (typed wrappers; server
  creates them, clients wait).
- **Client data sync:** snapshot + delta. Client requests its snapshot once; afterwards every server-side data
  mutation sends `{path, value}`. Client keeps a read-only replica (`ClientData.get/observe`) for the UI.
- **Leaderstats:** Cash and ⛏️ Mine Skill as abbreviated text.
- **Debug commands:** `/cash <n>`, `/skill <n>`, `/resetdata` — Studio, place owner and a config allowlist only,
  authorized on the server.

## Genre notes (research, Dec 2026)
- Reference game gates biomes by Speed thresholds that scale 900 → 10K → 40K → 170K → 700K → 2.5M → 17M → 700M;
  egg weight slows players ~20%+, so players keep a buffer above the gate.
- Pets earn $1/s at the start → billions/s at the end. Rare eggs take hours to hatch.
- Treadmill (unlocked by a base upgrade) is the unlimited free stat source; trails are flat multipliers on it.
- Extras common in the genre: pet Index with discovery rewards, Equip Best, Sell stand, Fuse 3 duplicates,
  size/mutation variants, offline earnings, group-join reward chest, chat announcement for secret spawns.

## v1 extras (decided by Claude, user delegated)
- In v1: **Index** (per-zone collection with discovery rewards), **Equip Best**, **Sell crystals** (hub stand),
  **Offline earnings** (capped), **Group reward chest**, **Secret-find chat announcement**.
- Later: Fuse 3 duplicates, size/shiny mutations, trading.

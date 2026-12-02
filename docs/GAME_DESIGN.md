# Crack A Geode — Game Design

Status: pre-production. Decisions below are locked unless marked **OPEN**.

## Core loop
1. Spawn at your **Camp** (personal base plot near the mine entrance).
2. Descend into the **shared mine** (one mine per server, all players).
3. Find geodes embedded in rock walls; **click repeatedly** to mine them (rock chips fly off each hit).
4. **Carry one geode at a time** back to camp. Heavier/rarer geodes slow your walk speed.
5. Place it on a pedestal: a **floating text timer** counts down, then it cracks open revealing a crystal.
6. Crystals sit in camp and generate **cash/sec** and **passive Mine Skill/sec**.
7. Spend cash on upgrades; Mine Skill unlocks deeper zones → rarer geodes.

## Mine Skill (the "number go up")
- Displayed as a pickaxe icon + number.
- Sources:
  - **Training:** hit a practice node (rock node) over and over, like a treadmill. Each hit = +Mine Skill.
  - **Passive:** crystals in camp generate Mine Skill over time.
- Uses: gates zones (barrier walls show required ⛏️ value; pickaxe bounces off if too low).
  **OPEN:** does Mine Skill also affect clicks-per-geode / mining speed?

## Zones (v1 = 3)
| # | Zone | Gate |
|---|---|---|
| 1 | Quarry (working name) | none |
| 2 | Copper Tunnels (working name) | ⛏️ OPEN |
| 3 | Crystal Caverns (working name) | ⛏️ OPEN |
Later: Magma Depths, Frozen Hollow, The Core.

## Threat: Cave collapse
- Player vs mine only — **no PvP stealing**.
- **OPEN:** trigger (per-zone stability meter vs timed vs random), warning signs, penalty (lose carried geode?
  respawn at camp?), how tunnels reset.

## Rebirth
- Resets progress in exchange for a permanent **cash multiplier**.
- **OPEN:** what resets, cost curve, multiplier per rebirth.

## Monetization (genre standard)
**OPEN:** final list. Candidate set: 2x Cash pass, 2x Mine Skill pass, VIP, extra pedestal slots, faster crack
timer, auto-train, cash packs (dev products), instant-crack (dev product), luck boost, starter pack.

## UI
- Very poppy and bubbly: big rounded buttons, thick outlines, bouncy tween animations, bright saturated colors.
- HUD: Cash, Mine Skill (⛏️ + number), Rebirth button, Shop button.

## Open questions backlog
- Rarity tiers and weights per zone; crystal value curve.
- Economy numbers (upgrade costs, income rates, crack timers).
- Pedestal count / camp expansion.
- Data persistence library choice.

# Crack A Geode — Art Style

## Pillars
1. **Low poly, faceted.** Flat shading, visible facets, no smoothing. Silhouette first, detail never.
2. **Roblox stud texture** on built surfaces (camp floors, plots, platforms, barrier frames). Classic studs look.
3. **Bright and readable.** Saturated colors, strong value contrast between rock (dark/muted) and geode/crystal
   (bright, glowing). A player should spot a geode across a tunnel instantly.
4. **Chunky, toy-like proportions.** Oversized pickaxes, thick beams, rounded-ish blocky shapes.

## Poly budgets (triangles)
| Asset | Budget |
|---|---|
| Geode (closed) | 80–250 |
| Crystal (revealed) | 50–200 |
| Pickaxe | 100–300 |
| Rocks / rubble | 20–120 |
| Props (minecart, beams, lanterns) | 100–500 |

## Materials & color
- Rock: SmoothPlastic or Slate, muted per-zone palette.
- Geode shell: matte, slightly warm grey/brown exterior.
- Crystal interiors: Neon or Glass + PointLight, one hue per rarity.
- Mesh color via vertex/flat material colors in Blender, kept to a few solid colors — no painted textures.

## Zone palettes (draft)
| Zone | Rock | Accent |
|---|---|---|
| Quarry | warm tan / sandstone | lantern yellow |
| Copper Tunnels | rust brown | copper orange, teal patina |
| Crystal Caverns | deep indigo | cyan, magenta glow |

## Rarity colors (CS-style skin tiers)
Common #B0C3D9 · Uncommon #5E98D9 · Rare #4B69FF · Epic #8847FF · Legendary #D32CE6 · Mythic #EB4B4B ·
(Secret, if added) #E4AE39. Source of truth: `docs/GAME_DESIGN.md`.

## Per-zone geodes
Every zone has its own geode models matching its rock palette; crystal interiors use the rarity color.

## UI style
Poppy and bubbly: rounded corners (UICorner large radius), thick dark UIStroke outlines, bold cartoon font
(e.g. Fredoka One / Luckiest Guy class), gradient fills, bouncy scale tweens on hover/press, floating "+number"
popups. Pickaxe icon for Mine Skill everywhere it is shown.

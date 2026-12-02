---
name: lowpoly-asset
description: Make a low-poly 3D asset for Crack A Geode in Blender (via Blender MCP) and get it into Roblox Studio. Use for any geode, crystal, pickaxe, rock, prop or mesh request.
---

# Low-poly asset pipeline

1. Read `docs/ART_STYLE.md` — poly budget, palette, rarity colors.
2. In Blender (Blender MCP):
   - Build from primitives (ico spheres with low subdivisions, cubes, cylinders with 6–8 sides); use
     decimate / random vertex jitter for faceted rock shapes.
   - Flat shading only. Apply scale/rotation. Origin at the base center (props) or center (geodes/crystals).
   - Scale: 1 Blender unit = 1 stud; keep real in-game size in mind.
   - Colors as a few solid materials, no image textures. Separate glowing parts (crystal interiors) into their
     own object/mesh so they can get Neon material + light in Roblox.
   - Check triangle count against the budget.
   - Export FBX or glTF to `assets/models/<category>/<name>.fbx` (keep the `.blend` in `assets/blender/`).
3. Import into Roblox: use the Studio MCP `rbx-import-asset` skill (Open Cloud upload; needs the place published
   and an API key). Record the resulting asset IDs in `src/shared/Config/Assets.luau`.
4. In Studio: apply materials/colors, add lights for glowing parts, store templates under
   `ReplicatedStorage.Assets` (or `ServerStorage.Assets` if server-only).
5. Screenshot in Studio and sanity-check the look against the art style before calling it done.

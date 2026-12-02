--!strict
-- World layout tuning + the tag/attribute CONTRACT between the greybox world (built by studio/WorldBuilder.luau)
-- and runtime code. Later features (camps, mining, collapse, gates) must find world objects ONLY through the tags
-- and attributes declared here, never by instance path.
--
-- Contract (what is tagged, which attributes it carries):
--   Camp             Model   CampId (1..CAMP_COUNT), OwnerUserId (0 = free)
--   PedestalSlot     Part    CampId, SlotIndex (1..PEDESTAL_SLOTS_PER_CAMP). A geode/crystal sits on the part's top.
--   TrainingNodeSpot Part    CampId. Flat pad; the training node goes on top of it.
--   CampSpawn        Part    CampId. Plain Part (NOT a SpawnLocation); LookVector faces the hub. Respawn the camp
--                            owner on top of it.
--   CampSign         Part    CampId. Owner board; children SurfaceGui "OwnerGuiFront"/"OwnerGuiBack", each with a
--                            TextLabel "OwnerLabel" (placeholder text CAMP_SIGN_FREE_TEXT).
--   HubStand         Model   StandId (one of HUB_STAND_IDS). PrimaryPart = counter block.
--   MineEntrance     Part    (none). Sign board over the ramp at the top of the mine (wave countdown can go here).
--   GeodeSpawn       Part    Zone (1..#Zones), SpawnId (unique string, e.g. "Z1_03"). Invisible, CanCollide/
--                            CanQuery/CanTouch false. Bottom face rests on the cave floor (geode sits there).
--   MineRegion       Part    Zone. Invisible box covering that zone (CanQuery true, CanCollide/CanTouch false). Use
--                            spatial queries (GetPartBoundsInBox / OverlapParams) to tell "in mine / which zone".
--                            Regions start ~2 studs below the surface, so the very top of the entrance ramp is not
--                            "in the mine" yet.
--   ZoneGate         Part    Zone (the zone it leads INTO), RequiredMineSkill. Solid barrier (CanCollide true).

export type Palette = {
	Rock: Color3, -- cave walls
	RockDark: Color3, -- ceilings, rock chunks
	Floor: Color3,
	Accent: Color3, -- main light color (lanterns / copper / cyan crystals)
	Accent2: Color3, -- secondary light color (teal patina / magenta crystals)
}

export type ZoneDef = {
	Id: number,
	Name: string,
	RequiredMineSkill: number, -- 0 = no gate
	-- Walking path (studs) from the deepest geode spot of the zone back to a camp. At base walk speed 16 studs/s:
	-- 240 ≈ 15 s, 480 ≈ 30 s, 720 ≈ 45 s. Used as a design target / for verification, not by runtime logic.
	TargetPathLength: number,
	GeodeSpawnCount: number,
	Palette: Palette,
}

export type HubStandDef = {
	Id: string,
	Label: string,
	Color: Color3,
	Position: Vector2, -- (x, z) on the hub plaza, hub center = (0, 0)
}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local TAGS = table.freeze({
	Camp = "Camp",
	PedestalSlot = "PedestalSlot",
	TrainingNodeSpot = "TrainingNodeSpot",
	CampSpawn = "CampSpawn",
	CampSign = "CampSign",
	HubStand = "HubStand",
	MineEntrance = "MineEntrance",
	GeodeSpawn = "GeodeSpawn",
	MineRegion = "MineRegion",
	ZoneGate = "ZoneGate",
})

local ATTRIBUTES = table.freeze({
	CampId = "CampId",
	OwnerUserId = "OwnerUserId",
	SlotIndex = "SlotIndex",
	Zone = "Zone",
	SpawnId = "SpawnId",
	RequiredMineSkill = "RequiredMineSkill",
	StandId = "StandId",
})

local HUB_STAND_IDS: { string } = { "PickaxeShop", "Sell", "Rebirth", "Index", "GroupChest" }
table.freeze(HUB_STAND_IDS)

local HUB_STANDS: { HubStandDef } = {
	{ Id = "PickaxeShop", Label = "Pickaxes", Color = hex("4FB3FF"), Position = Vector2.new(-24, -36) },
	{ Id = "Sell", Label = "Sell", Color = hex("4CD964"), Position = Vector2.new(8, -36) },
	{ Id = "Rebirth", Label = "Rebirth", Color = hex("C86BFF"), Position = Vector2.new(38, -24) },
	{ Id = "Index", Label = "Index", Color = hex("FF6FAE"), Position = Vector2.new(-24, 36) },
	{ Id = "GroupChest", Label = "Group Chest", Color = hex("FFC93C"), Position = Vector2.new(8, 36) },
}
for _, stand in HUB_STANDS do
	table.freeze(stand)
end
table.freeze(HUB_STANDS)

local function zone(def: ZoneDef): ZoneDef
	table.freeze(def.Palette)
	return table.freeze(def)
end

-- docs/GAME_DESIGN.md "Zones" + docs/ART_STYLE.md "Zone palettes"
local ZONES: { ZoneDef } = {
	zone({
		Id = 1,
		Name = "Quarry",
		RequiredMineSkill = 0,
		TargetPathLength = 240,
		GeodeSpawnCount = 8,
		Palette = {
			Rock = hex("C9A66B"),
			RockDark = hex("9C7A48"),
			Floor = hex("B48F5C"),
			Accent = hex("FFD45C"),
			Accent2 = hex("FFB347"),
		},
	}),
	zone({
		Id = 2,
		Name = "Copper Tunnels",
		RequiredMineSkill = 10_000,
		TargetPathLength = 480,
		GeodeSpawnCount = 10,
		Palette = {
			Rock = hex("7A4A32"),
			RockDark = hex("5A3424"),
			Floor = hex("6B4430"),
			Accent = hex("E8803A"),
			Accent2 = hex("3FC1AE"),
		},
	}),
	zone({
		Id = 3,
		Name = "Crystal Caverns",
		RequiredMineSkill = 100_000,
		TargetPathLength = 720,
		GeodeSpawnCount = 12,
		Palette = {
			Rock = hex("3A3470"),
			RockDark = hex("26214F"),
			Floor = hex("332D63"),
			Accent = hex("3FF0FF"),
			Accent2 = hex("FF4FD8"),
		},
	}),
}
table.freeze(ZONES)

-- Bright camp accent colors, one per CampId.
local CAMP_COLORS: { Color3 } = {
	hex("FF6B6B"),
	hex("FFA94D"),
	hex("FFD43B"),
	hex("69DB7C"),
	hex("38D9A9"),
	hex("4DABF7"),
	hex("9775FA"),
	hex("F783AC"),
}
table.freeze(CAMP_COLORS)

return table.freeze({
	ROOT_NAME = "World", -- Workspace.World, rebuilt from scratch by studio/WorldBuilder.luau

	-- One camp per player; servers are capped at CAMP_COUNT players.
	CAMP_COUNT = 8,
	PEDESTAL_SLOTS_PER_CAMP = 20,
	DEFAULT_ACTIVE_PEDESTALS = 6, -- plot upgrades unlock the rest (camp-pedestals feature)
	CAMP_SIGN_FREE_TEXT = "Free Camp",

	Tags = TAGS,
	Attributes = ATTRIBUTES,
	HubStandIds = HUB_STAND_IDS,
	HubStands = HUB_STANDS,
	Zones = ZONES,
	CampColors = CAMP_COLORS,

	-- Builder: true shows GeodeSpawn markers as faint boxes (debugging spawn placement).
	DEBUG_SHOW_MARKERS = false,

	-- Surface layout (studs). Hub center = world origin, ground top = y 0.
	Surface = table.freeze({
		GroundHalfSize = 420, -- ground slab also covers the whole mine footprint
		GroundThickness = 2, -- mine ceilings stay below -GroundThickness
		BoundaryHalfSize = 165, -- hedge + invisible wall square around hub and camps
		BoundaryHeight = 60,
		GroundColor = hex("7BC657"),
		HedgeColor = hex("4E9A3A"),
	}),

	Hub = table.freeze({
		PlazaHalfSize = 55, -- square stud plaza
		PlazaThickness = 0.4,
		PlazaColor = hex("F2E3C6"),
		SpawnPosition = Vector2.new(-38, 0), -- neutral SpawnLocation, faces the mine entrance (+X)
		SpawnSize = 12,
	}),

	Camps = table.freeze({
		RingRadius = 98, -- hub center → camp center
		RingStartAngle = 22.5, -- degrees; camp i sits at RingStartAngle + (i-1) * 360 / CAMP_COUNT
		PlotSize = 44,
		PlotThickness = 0.6,
		PedestalColumns = 5,
		PedestalSpacing = Vector2.new(7, 6), -- (x, z) between slot centers
		PedestalFirstRowZ = 1, -- camp-local z of the first (front) row; local -Z faces the hub
		PedestalSize = Vector3.new(4, 1.6, 4),
		CampSpawnLocal = Vector2.new(0, -10),
		TrainingNodeLocal = Vector2.new(14, -12),
		SignLocalZ = -20,
	}),

	-- Mine entrance: open pit in the hub with a ramp going down +X into Zone 1.
	Mine = table.freeze({
		PitMin = Vector2.new(-10, -8), -- (x, z) hole in ground + plaza
		PitMax = Vector2.new(14, 8),
		WallThickness = 4,
		LightSpacing = 24, -- studs between wall lights / crystal clusters
		RockChunkSpacing = 7,
		GeodeSpawnSize = 4,
	}),
})

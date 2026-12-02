--!strict
-- Crack A Geode — greybox world builder (M1 world-greybox).
--
-- NOT a runtime script: studio/ is not mapped in default.project.json, so this never ships with the game.
-- It (re)builds the whole greybox world under Workspace.<WorldConfig.ROOT_NAME> from code, so the level is
-- reproducible from git even though Workspace geometry lives in the place file.
--
-- How to run (Studio, Edit mode, with `rojo serve` connected so ReplicatedStorage.Shared.Config.WorldConfig exists):
--   * Studio MCP: execute_luau with this file's full source (datamodel Edit), or
--   * paste the whole file into the Studio command bar and press Enter.
-- Then save the place (File > Save / MCP save_place).
--
-- Idempotent: destroys Workspace.World (plus the template Baseplate/SpawnLocation if present) and rebuilds it.
-- Uses a fixed random seed, so every run produces the same world. Everything is anchored Parts — no Terrain.
--
-- Tuning numbers + the tag/attribute contract live in src/shared/Config/WorldConfig.luau. The cave geometry
-- (room boxes below) is level design data and lives here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local function findConfigModule(): ModuleScript
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configFolder = shared and shared:FindFirstChild("Config")
	local module = configFolder and configFolder:FindFirstChild("WorldConfig")
	assert(
		module and module:IsA("ModuleScript"),
		"ReplicatedStorage.Shared.Config.WorldConfig not found - connect Rojo (rojo serve) before running the builder"
	)
	return module
end

-- Require a clone: require() caches per instance, so this always reads the current WorldConfig source.
local Config = require(findConfigModule():Clone()) :: any

local TAGS = Config.Tags
local ATTR = Config.Attributes
local T: number = Config.Mine.WallThickness
local TOP: number = -Config.Surface.GroundThickness -- underside of the ground slab; caves stay below it
local SEED = 20261201

local rng = Random.new(SEED)

local V2 = Vector2.new
local V3 = Vector3.new

local WHITE = Color3.new(1, 1, 1)
local OUTLINE = Color3.fromHex("1E1633")
local WOOD = Color3.fromHex("8B5A2B")
local WOOD_DARK = Color3.fromHex("5C3A1E")
local GOLD = Color3.fromHex("FFC93C")
local PEDESTAL_COLOR = Color3.fromHex("F4F1EA")
local TRAINING_SPOT_COLOR = Color3.fromHex("FFA62B")
local SPAWN_COLOR = Color3.fromHex("FFE066")
local FONT = Enum.Font.FredokaOne
local ROCK_MATERIAL = Enum.Material.SmoothPlastic -- flat low-poly rock (docs/ART_STYLE.md)

--------------------------------------------------------------------------------------------------------------------
-- Instance helpers
--------------------------------------------------------------------------------------------------------------------

type Props = { [string]: any }

local partCount = 0

local function block(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	props: Props?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.CFrame = cf
	if props then
		for key, value in props do
			(p :: any)[key] = value
		end
	end
	p.Parent = parent
	partCount += 1
	return p
end

local function bounds(
	parent: Instance,
	name: string,
	minV: Vector3,
	maxV: Vector3,
	color: Color3,
	material: Enum.Material?,
	props: Props?
): Part?
	local size = maxV - minV
	if size.X < 0.05 or size.Y < 0.05 or size.Z < 0.05 then
		return nil
	end
	return block(parent, name, CFrame.new((minV + maxV) / 2), size, color, material, props)
end

-- Classic stud look: SurfaceType.Studs renders on Plastic in current Studio (verified by screenshot).
local function studs<P>(p: P): P
	local part = p :: any
	part.Material = Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Studs
	return p
end

local function makeInvisible(p: BasePart)
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
end

local function folder(name: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function textLabel(parent: Instance, name: string, text: string, strokeThickness: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.92, 0.9)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = WHITE
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = strokeThickness
	stroke.Color = OUTLINE
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function surfaceText(part: BasePart, face: Enum.NormalId, text: string, guiName: string?, labelName: string?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = guiName or ("Text" .. face.Name)
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.Parent = part
	textLabel(gui, labelName or "Label", text, 6)
end

local function billboard(part: BasePart, text: string, size: Vector2, offsetY: number, maxDistance: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Billboard"
	gui.Size = UDim2.fromScale(size.X, size.Y) -- scale = studs for BillboardGui
	gui.StudsOffsetWorldSpace = V3(0, offsetY, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = maxDistance
	gui.Parent = part
	textLabel(gui, "Label", text, 3)
end

local function pointLight(part: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
end

local function commas(n: number): string
	local reversed = string.reverse(tostring(math.floor(n)))
	local grouped = string.gsub(reversed, "(%d%d%d)", "%1,")
	local result = string.gsub(string.reverse(grouped), "^,", "")
	return result
end

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

-- A rectangle (x, z) with a rectangular hole, as four rectangles {min, max}.
local function rectsAroundHole(half: number, holeMin: Vector2, holeMax: Vector2): { { Vector2 } }
	return {
		{ V2(-half, -half), V2(holeMin.X, half) },
		{ V2(holeMax.X, -half), V2(half, half) },
		{ V2(holeMin.X, holeMax.Y), V2(holeMax.X, half) },
		{ V2(holeMin.X, -half), V2(holeMax.X, holeMin.Y) },
	}
end

--------------------------------------------------------------------------------------------------------------------
-- Mine layout data (level design). All coordinates in studs; (x, z) interiors; hub center = origin, ground top = 0.
-- Route: hub pit ramp (+X) → Quarry → Gate 1 → Copper Descent → Junction → Copper Tunnel (+Z) → Copper Chamber →
-- Gate 2 → Crystal Descent → Crystal Grotto → Crystal Tunnel (-Z) → Geode Vault.
--------------------------------------------------------------------------------------------------------------------

type Opening = { a: number, b: number, h: number? } -- along-wall range, opening height (nil = full height)

type Box = {
	name: string,
	zone: number,
	min: Vector2, -- interior (x, z)
	max: Vector2,
	floor: number, -- floor height (at the min end for sloped boxes)
	floorEnd: number?, -- sloped boxes: floor height at the max end
	slope: string?, -- "X" | "Z"
	height: number, -- interior height above the floor
	noCeiling: boolean?,
	lights: boolean?,
	decor: boolean?,
	pocket: boolean?,
	pocketBack: string?, -- side of the pocket's back wall
	-- each side: nil = solid wall, "open" = no wall, { Opening } = wall with openings
	N: any,
	S: any,
	E: any,
	W: any,
}

type Centerpiece = { zone: number, position: Vector3, scale: number }

type GateDef = { zone: number, x: number, zMin: number, zMax: number, floor: number, height: number }

local boxes: { Box } = {}
local spawnCandidates: { { Vector3 } } = {}
for zoneId = 1, #Config.Zones do
	spawnCandidates[zoneId] = {}
end

local POCKET_DEPTH = 12 -- from the room's interior edge (includes the room's wall thickness)

local function addBox(box: Box): Box
	table.insert(boxes, box)
	return box
end

local function opening(room: Box, side: string, a: number, b: number, h: number?)
	local roomAny = room :: any
	local list = roomAny[side]
	if list == nil then
		list = {}
		roomAny[side] = list
	end
	assert(type(list) == "table", `{room.name}.{side} is open; cannot add an opening`)
	table.insert(list, { a = a, b = b, h = h })
end

local OPPOSITE = { N = "S", S = "N", E = "W", W = "E" }

-- Side pocket (alcove) on a room wall; its center becomes a geode spawn candidate.
local function pocket(room: Box, side: string, a: number, b: number, h: number)
	opening(room, side, a, b, h)
	local d = POCKET_DEPTH
	local c = T + (d - T) / 2
	local mid = (a + b) / 2
	local minV, maxV, center
	if side == "N" then
		minV, maxV, center = V2(a, room.max.Y), V2(b, room.max.Y + d), V2(mid, room.max.Y + c)
	elseif side == "S" then
		minV, maxV, center = V2(a, room.min.Y - d), V2(b, room.min.Y), V2(mid, room.min.Y - c)
	elseif side == "E" then
		minV, maxV, center = V2(room.max.X, a), V2(room.max.X + d, b), V2(room.max.X + c, mid)
	else
		minV, maxV, center = V2(room.min.X - d, a), V2(room.min.X, b), V2(room.min.X - c, mid)
	end
	local box: Box = {
		name = `{room.name}_Pocket{side}{math.floor(mid)}`,
		zone = room.zone,
		min = minV,
		max = maxV,
		floor = room.floor,
		height = h,
		pocket = true,
		pocketBack = side,
	}
	local boxAny = box :: any
	boxAny[OPPOSITE[side]] = "open" -- the side facing the room
	addBox(box)
	table.insert(spawnCandidates[room.zone], V3(center.X, room.floor, center.Y))
end

local function floorSpots(zoneId: number, spots: { Vector3 })
	for _, spot in spots do
		table.insert(spawnCandidates[zoneId], spot)
	end
end

-- Zone 1: Quarry ------------------------------------------------------------------------------------------------
local pitMin: Vector2 = Config.Mine.PitMin
local pitMax: Vector2 = Config.Mine.PitMax

addBox({
	name = "EntranceRamp",
	zone = 1,
	min = V2(pitMin.X, pitMin.Y),
	max = V2(50, pitMax.Y),
	floor = 0,
	floorEnd = -26,
	slope = "X",
	height = 12,
	noCeiling = true, -- open pit at the top, ground slab above the rest
	lights = true,
	decor = true,
	W = "open",
	E = "open",
})

local quarry = addBox({
	name = "Quarry",
	zone = 1,
	min = V2(50, -40),
	max = V2(122, 40),
	floor = -26,
	height = 22,
	lights = true,
	decor = true,
})
opening(quarry, "W", pitMin.Y, pitMax.Y, nil)
opening(quarry, "E", -9, 9, 16)
pocket(quarry, "N", 62, 74, 10)
pocket(quarry, "N", 96, 108, 10)
pocket(quarry, "S", 70, 82, 10)
pocket(quarry, "S", 100, 112, 10)
floorSpots(1, { V3(60, -26, -30), V3(114, -26, 30), V3(88, -26, 24), V3(92, -26, -24), V3(114, -26, -30) })

addBox({
	name = "Gate1Hall",
	zone = 1,
	min = V2(122, -9),
	max = V2(140, 9),
	floor = -26,
	height = 16,
	W = "open",
	E = "open",
})

-- Zone 2: Copper Tunnels ----------------------------------------------------------------------------------------
addBox({
	name = "CopperDescent",
	zone = 2,
	min = V2(140, -9),
	max = V2(190, 9),
	floor = -26,
	floorEnd = -40,
	slope = "X",
	height = 16,
	lights = true,
	decor = true,
	W = "open",
	E = "open",
})

local junction = addBox({
	name = "Junction",
	zone = 2,
	min = V2(190, -30),
	max = V2(230, 30),
	floor = -40,
	height = 18,
	lights = true,
	decor = true,
})
opening(junction, "W", -9, 9, 16)
opening(junction, "N", 201, 219, 16)
pocket(junction, "S", 196, 208, 10)
pocket(junction, "S", 214, 226, 10)
pocket(junction, "E", -6, 6, 10)

local copperTunnel = addBox({
	name = "CopperTunnel",
	zone = 2,
	min = V2(201, 30),
	max = V2(219, 100),
	floor = -40,
	height = 16,
	lights = true,
	decor = true,
	S = "open",
	N = "open",
})
pocket(copperTunnel, "E", 50, 62, 10)
pocket(copperTunnel, "W", 74, 86, 10)

local copperChamber = addBox({
	name = "CopperChamber",
	zone = 2,
	min = V2(190, 100),
	max = V2(250, 140),
	floor = -40,
	height = 18,
	lights = true,
	decor = true,
})
opening(copperChamber, "S", 201, 219, 16)
opening(copperChamber, "E", 111, 129, 16)
pocket(copperChamber, "N", 200, 212, 10)
pocket(copperChamber, "N", 226, 238, 10)
floorSpots(2, { V3(196, -40, 22), V3(224, -40, -22), V3(196, -40, 134), V3(244, -40, 106) })

addBox({
	name = "Gate2Hall",
	zone = 2,
	min = V2(250, 111),
	max = V2(268, 129),
	floor = -40,
	height = 16,
	W = "open",
	E = "open",
})

-- Zone 3: Crystal Caverns ---------------------------------------------------------------------------------------
addBox({
	name = "CrystalDescent",
	zone = 3,
	min = V2(268, 111),
	max = V2(318, 129),
	floor = -40,
	floorEnd = -60,
	slope = "X",
	height = 16,
	lights = true,
	decor = true,
	W = "open",
	E = "open",
})

local grotto = addBox({
	name = "CrystalGrotto",
	zone = 3,
	min = V2(318, 90),
	max = V2(378, 150),
	floor = -60,
	height = 26,
	lights = true,
	decor = true,
})
opening(grotto, "W", 111, 129, 16)
opening(grotto, "S", 339, 357, 16)
pocket(grotto, "N", 330, 342, 12)
pocket(grotto, "N", 356, 368, 12)
pocket(grotto, "E", 114, 126, 12)

local crystalTunnel = addBox({
	name = "CrystalTunnel",
	zone = 3,
	min = V2(339, 30),
	max = V2(357, 90),
	floor = -60,
	height = 16,
	lights = true,
	decor = true,
	N = "open",
	S = "open",
})
pocket(crystalTunnel, "W", 52, 64, 12)

local vault = addBox({
	name = "GeodeVault",
	zone = 3,
	min = V2(320, -40),
	max = V2(390, 30),
	floor = -60,
	height = 28,
	lights = true,
	decor = true,
})
opening(vault, "N", 339, 357, 16)
pocket(vault, "S", 336, 348, 12)
pocket(vault, "S", 366, 378, 12)
pocket(vault, "E", -16, -4, 12)
pocket(vault, "W", -10, 2, 12)
floorSpots(3, { V3(326, -60, 98), V3(372, -60, 142), V3(330, -60, 22), V3(382, -60, 20), V3(355, -60, -10) })

-- Gates sit in the gate halls, as X planes. zone = the zone the gate leads INTO.
local GATES: { GateDef } = {
	{ zone = 2, x = 131, zMin = -9, zMax = 9, floor = -26, height = 16 },
	{ zone = 3, x = 259, zMin = 111, zMax = 129, floor = -40, height = 16 },
}

local CENTERPIECES: { Centerpiece } = {
	{ zone = 1, position = V3(80, -26, 20), scale = 1 },
	{ zone = 1, position = V3(102, -26, -14), scale = 0.8 },
	{ zone = 2, position = V3(204, -40, 122), scale = 1 },
	{ zone = 2, position = V3(220, -40, -8), scale = 0.7 },
	{ zone = 3, position = V3(352, -60, 132), scale = 1 },
	{ zone = 3, position = V3(370, -60, 2), scale = 1.2 },
}

--------------------------------------------------------------------------------------------------------------------
-- Mine construction
--------------------------------------------------------------------------------------------------------------------

local function floorAt(box: Box, along: number): number
	if not box.slope or not box.floorEnd then
		return box.floor
	end
	local lo = if box.slope == "X" then box.min.X else box.min.Y
	local hi = if box.slope == "X" then box.max.X else box.max.Y
	local t = math.clamp((along - lo) / (hi - lo), 0, 1)
	return box.floor + (box.floorEnd - box.floor) * t
end

local function maxCeiling(box: Box): number
	return math.max(box.floor, box.floorEnd or box.floor) + box.height
end

local function minFloor(box: Box): number
	return math.min(box.floor, box.floorEnd or box.floor)
end

-- Sloped slab (floor or ceiling) for a sloped box. offsetY = height of the slab's reference surface above the floor;
-- the slab extends below that surface (floor) or above it (ceiling).
local function slopedSlab(parent: Instance, name: string, box: Box, offsetY: number, above: boolean, color: Color3)
	local floorEnd = box.floorEnd :: number
	local d = floorEnd - box.floor
	local center = V3((box.min.X + box.max.X) / 2, (box.floor + floorEnd) / 2 + offsetY, (box.min.Y + box.max.Y) / 2)
	local shift = CFrame.new(0, if above then T / 2 else -T / 2, 0)
	if box.slope == "X" then
		local length = box.max.X - box.min.X
		local frame = CFrame.new(center) * CFrame.Angles(0, 0, math.atan2(d, length))
		local size = V3(math.sqrt(length * length + d * d) + 0.2, T, box.max.Y - box.min.Y)
		block(parent, name, frame * shift, size, color, ROCK_MATERIAL)
	else
		local length = box.max.Y - box.min.Y
		local frame = CFrame.new(center) * CFrame.Angles(-math.atan2(d, length), 0, 0)
		local size = V3(box.max.X - box.min.X, T, math.sqrt(length * length + d * d) + 0.2)
		block(parent, name, frame * shift, size, color, ROCK_MATERIAL)
	end
end

type WallInfo = {
	box: Box,
	side: string,
	alongX: boolean,
	inner: number, -- fixed coordinate of the inner face
	inward: Vector3,
	solid: { { number } }, -- full-height solid segments {a0, a1}
	top: number,
}

local function buildWalls(box: Box, parent: Instance, palette: any): { WallInfo }
	local walls: { WallInfo } = {}
	local boxAny = box :: any
	local bottom = minFloor(box) - T
	local top = if box.noCeiling then TOP else math.min(maxCeiling(box) + T, TOP)
	for _, side in { "N", "S", "E", "W" } do
		local spec = boxAny[side]
		if spec == "open" then
			continue
		end
		local alongX = side == "N" or side == "S"
		if box.slope then
			assert((box.slope == "X") == alongX, `{box.name}: sloped boxes need open end sides`)
			assert(spec == nil, `{box.name}: openings on sloped walls are not supported`)
		end
		local f0, f1, inner, inward
		if side == "N" then
			f0, f1, inner, inward = box.max.Y, box.max.Y + T, box.max.Y, V3(0, 0, -1)
		elseif side == "S" then
			f0, f1, inner, inward = box.min.Y - T, box.min.Y, box.min.Y, V3(0, 0, 1)
		elseif side == "E" then
			f0, f1, inner, inward = box.max.X, box.max.X + T, box.max.X, V3(-1, 0, 0)
		else
			f0, f1, inner, inward = box.min.X - T, box.min.X, box.min.X, V3(1, 0, 0)
		end
		local startSide = if alongX then "W" else "S"
		local endSide = if alongX then "E" else "N"
		local a0 = (if alongX then box.min.X else box.min.Y) - (if boxAny[startSide] == "open" then 0 else T)
		local a1 = (if alongX then box.max.X else box.max.Y) + (if boxAny[endSide] == "open" then 0 else T)

		local function piece(from: number, to: number, y0: number, y1: number)
			if alongX then
				bounds(parent, "Wall" .. side, V3(from, y0, f0), V3(to, y1, f1), palette.Rock, ROCK_MATERIAL)
			else
				bounds(parent, "Wall" .. side, V3(f0, y0, from), V3(f1, y1, to), palette.Rock, ROCK_MATERIAL)
			end
		end

		local openings: { Opening } = table.clone(spec or {})
		table.sort(openings, function(x: Opening, y: Opening)
			return x.a < y.a
		end)
		local solid = {}
		local cursor = a0
		for _, op in openings do
			if op.a > cursor then
				piece(cursor, op.a, bottom, top)
				table.insert(solid, { cursor, op.a })
			end
			if op.h then
				piece(op.a, op.b, box.floor + op.h, top)
			end
			cursor = math.max(cursor, op.b)
		end
		if a1 > cursor then
			piece(cursor, a1, bottom, top)
			table.insert(solid, { cursor, a1 })
		end
		table.insert(walls, {
			box = box,
			side = side,
			alongX = alongX,
			inner = inner,
			inward = inward,
			solid = solid,
			top = top,
		})
	end
	return walls
end

local function wallPoint(wall: WallInfo, along: number, y: number, out: number): Vector3
	local base = if wall.alongX then V3(along, y, wall.inner) else V3(wall.inner, y, along)
	return base + wall.inward * out
end

local function randomAngles(maxTilt: number): CFrame
	return CFrame.Angles(
		rng:NextNumber(-maxTilt, maxTilt),
		rng:NextNumber(0, math.pi * 2),
		rng:NextNumber(-maxTilt, maxTilt)
	)
end

local function rockChunk(parent: Instance, position: Vector3, size: Vector3, palette: any)
	local color = if rng:NextNumber() < 0.5 then palette.Rock else palette.RockDark
	block(parent, "RockChunk", CFrame.new(position) * randomAngles(0.5), size, color, ROCK_MATERIAL)
end

local function decorateWall(wall: WallInfo, parent: Instance, palette: any)
	local spacing: number = Config.Mine.RockChunkSpacing
	local box = wall.box
	for _, seg in wall.solid do
		local a0, a1 = seg[1] + 2, seg[2] - 2
		local length = a1 - a0
		if length < 4 then
			continue
		end
		local count = math.max(1, math.floor(length / spacing))
		for k = 1, count do
			local along = a0 + (k - 0.5) * length / count + rng:NextNumber(-1, 1)
			local floorY = floorAt(box, along)
			if k % 2 == 1 then
				-- Boulder at the wall base.
				local size = V3(rng:NextNumber(3, 7), rng:NextNumber(3, 6), rng:NextNumber(3, 7))
				local y = floorY + size.Y * 0.3
				if y + size.Y / 2 <= wall.top then
					rockChunk(parent, wallPoint(wall, along, y, size.X * 0.15), size, palette)
				end
			else
				-- Faceted floor-to-ceiling rock slab leaning on the wall (breaks up the flat wall).
				local height = math.min(box.height + 2, wall.top - floorY)
				if height < 4 then
					continue
				end
				local depth = rng:NextNumber(2, 4)
				local size = V3(rng:NextNumber(4, 8), height, depth)
				local center = wallPoint(wall, along, floorY + height / 2 - 1, depth * 0.2)
				local facing = CFrame.lookAt(center, center + wall.inward)
				local cf = facing * CFrame.Angles(rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.3, 0.3), 0)
				local color = if rng:NextNumber() < 0.5 then palette.Rock else palette.RockDark
				block(parent, "RockSlab", cf, size, color, ROCK_MATERIAL)
			end
		end
	end
end

-- Zone light fixtures ----------------------------------------------------------------------------------------------

local fixtureIndex = 0

local function lantern(parent: Instance, anchor: Vector3, inward: Vector3, palette: any)
	local armCenter = anchor + inward * 0.8
	block(parent, "LanternArm", CFrame.lookAt(armCenter, armCenter + inward), V3(0.5, 0.5, 1.6), WOOD_DARK)
	local lampPos = anchor + inward * 1.6 - V3(0, 1.1, 0)
	local lamp = block(parent, "Lantern", CFrame.new(lampPos), V3(1.2, 1.6, 1.2), palette.Accent, Enum.Material.Neon)
	block(parent, "LanternCap", CFrame.new(lampPos + V3(0, 1, 0)), V3(1.6, 0.4, 1.6), WOOD_DARK)
	pointLight(lamp, lighten(palette.Accent, 0.35), 20, 0.9)
end

local function oreVein(parent: Instance, anchor: Vector3, inward: Vector3, palette: any)
	fixtureIndex += 1
	local color = if fixtureIndex % 2 == 0 then palette.Accent2 else palette.Accent
	local main
	for i = 1, 3 do
		local offset = V3(rng:NextNumber(-1.5, 1.5), rng:NextNumber(-1.5, 1.5), rng:NextNumber(-1.5, 1.5))
		offset -= inward * offset:Dot(inward) -- keep blobs on the wall plane
		local size = V3(rng:NextNumber(1, 2.4), rng:NextNumber(1, 2.4), rng:NextNumber(1, 2.4))
		local blob = block(
			parent,
			"OreVein",
			CFrame.new(anchor + offset + inward * 0.3) * randomAngles(0.8),
			size,
			color,
			Enum.Material.Neon
		)
		if i == 1 then
			main = blob
		end
	end
	pointLight(main :: Part, color, 20, 1)
end

local function crystalSpike(parent: Instance, base: Vector3, height: number, width: number, tilt: number, color: Color3)
	local frame = CFrame.new(base)
		* CFrame.Angles(rng:NextNumber(-tilt, tilt), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-tilt, tilt))
		* CFrame.new(0, height / 2 - 0.6, 0)
		* CFrame.Angles(0, math.pi / 4, 0)
	return block(parent, "Crystal", frame, V3(width, height, width), color, Enum.Material.Neon)
end

local function crystalCluster(parent: Instance, base: Vector3, palette: any, scale: number)
	fixtureIndex += 1
	local color = if fixtureIndex % 2 == 0 then palette.Accent2 else palette.Accent
	local main = crystalSpike(parent, base, 5 * scale, 1.4 * scale, 0.15, color)
	for _ = 1, 2 do
		local offset = V3(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5)) * scale
		crystalSpike(parent, base + offset, rng:NextNumber(2, 3.5) * scale, scale, 0.6, color)
	end
	pointLight(main, color, 20, 1.2)
end

local function fixture(zoneId: number, parent: Instance, wall: WallInfo, along: number, palette: any)
	local floorY = floorAt(wall.box, along)
	if zoneId == 3 then
		crystalCluster(parent, wallPoint(wall, along, floorY, 1.6), palette, 1)
		return
	end
	local y = floorY + 7
	if y > wall.top - 1.5 then
		return
	end
	if zoneId == 1 then
		lantern(parent, wallPoint(wall, along, y, 0), wall.inward, palette)
	else
		oreVein(parent, wallPoint(wall, along, y, 0), wall.inward, palette)
	end
end

local function lightWall(zoneId: number, wall: WallInfo, parent: Instance, palette: any, phase: number)
	local spacing: number = Config.Mine.LightSpacing
	for _, seg in wall.solid do
		local a0, a1 = seg[1] + 3, seg[2] - 3
		local length = a1 - a0
		if length < 2 then
			continue
		end
		local count = math.max(1, math.floor(length / spacing + phase))
		for k = 1, count do
			fixture(zoneId, parent, wall, a0 + (k - 0.5) * length / count, palette)
		end
	end
end

local function centerpiece(parent: Instance, piece: Centerpiece, palette: any)
	local s = piece.scale
	local base = piece.position
	if piece.zone == 3 then
		block(parent, "CrystalBase", CFrame.new(base) * randomAngles(0.2), V3(8, 3, 8) * s, palette.RockDark)
		local main = crystalSpike(parent, base, 16 * s, 3 * s, 0.05, palette.Accent)
		for i = 1, 6 do
			local offset = V3(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)) * s
			local color = if i % 2 == 0 then palette.Accent2 else palette.Accent
			crystalSpike(parent, base + offset, rng:NextNumber(5, 11) * s, rng:NextNumber(1.4, 2.4) * s, 0.5, color)
		end
		pointLight(main, palette.Accent, 32, 1.5)
		local second = crystalSpike(parent, base + V3(2, 0, -2) * s, 9 * s, 2 * s, 0.3, palette.Accent2)
		pointLight(second, palette.Accent2, 26, 1.2)
		return
	end
	-- Rubble pile (Quarry) / ore boulder (Copper)
	for _ = 1, 5 do
		local size = V3(rng:NextNumber(3, 7), rng:NextNumber(3, 6), rng:NextNumber(3, 7)) * s
		local offset = V3(rng:NextNumber(-3, 3), size.Y * 0.3, rng:NextNumber(-3, 3)) * s
		rockChunk(parent, base + offset, size, palette)
	end
	if piece.zone == 2 then
		for i = 1, 4 do
			local color = if i % 2 == 0 then palette.Accent2 else palette.Accent
			local offset = V3(rng:NextNumber(-3, 3), rng:NextNumber(1, 4), rng:NextNumber(-3, 3)) * s
			local blob = block(
				parent,
				"OreVein",
				CFrame.new(base + offset) * randomAngles(0.8),
				V3(2, 2, 2) * s,
				color,
				Enum.Material.Neon
			)
			if i <= 2 then
				pointLight(blob, color, 22, 1)
			end
		end
	else
		local postBase = base + V3(4, 0, 4) * s
		block(parent, "LanternPost", CFrame.new(postBase + V3(0, 4, 0)), V3(0.8, 8, 0.8), WOOD)
		local lamp = block(
			parent,
			"Lantern",
			CFrame.new(postBase + V3(0, 8.6, 0)),
			V3(1.4, 1.8, 1.4),
			palette.Accent,
			Enum.Material.Neon
		)
		pointLight(lamp, lighten(palette.Accent, 0.35), 26, 1)
	end
end

local function buildBox(box: Box, parent: Instance, palette: any)
	local model = folder(box.name, parent)
	local center = (box.min + box.max) / 2
	if box.slope then
		slopedSlab(model, "Floor", box, 0, false, palette.Floor)
		if not box.noCeiling then
			slopedSlab(model, "Ceiling", box, box.height, true, palette.RockDark)
		end
	else
		bounds(
			model,
			"Floor",
			V3(box.min.X, box.floor - T, box.min.Y),
			V3(box.max.X, box.floor, box.max.Y),
			palette.Floor,
			ROCK_MATERIAL
		)
		local ceiling = box.floor + box.height
		if not box.noCeiling then
			bounds(
				model,
				"Ceiling",
				V3(box.min.X, ceiling, box.min.Y),
				V3(box.max.X, math.min(ceiling + T, TOP), box.max.Y),
				palette.RockDark,
				ROCK_MATERIAL
			)
		end
	end

	local walls = buildWalls(box, model, palette)
	local decor = folder("Decor", model)
	for i, wall in walls do
		if box.decor then
			decorateWall(wall, decor, palette)
		end
		if box.lights then
			lightWall(box.zone, wall, decor, palette, if i % 2 == 0 then 0.5 else 0)
		end
	end

	-- Every pocket gets one small fixture near a back corner so it is never pitch black.
	if box.pocket and box.pocketBack then
		for _, wall in walls do
			if wall.side == box.pocketBack then
				local lo = if wall.alongX then box.min.X else box.min.Y
				fixture(box.zone, decor, wall, lo + 2.2, palette)
			end
		end
	end
	model:SetAttribute(ATTR.Zone, box.zone)
	model:SetAttribute("Center", V3(center.X, box.floor, center.Y))
end

local function buildGate(gate: GateDef, parent: Instance)
	local zoneDef = Config.Zones[gate.zone]
	local palette = zoneDef.Palette
	local model = Instance.new("Model")
	model.Name = `ZoneGate{gate.zone}`
	local top = gate.floor + gate.height
	local beamBottom = top - 3

	local barrier = bounds(
		model,
		"Barrier",
		V3(gate.x - 0.75, gate.floor, gate.zMin),
		V3(gate.x + 0.75, beamBottom, gate.zMax),
		palette.Accent,
		Enum.Material.Neon,
		{ CanCollide = true, CastShadow = false, Transparency = 0.6 }
	) :: Part
	barrier:AddTag(TAGS.ZoneGate)
	barrier:SetAttribute(ATTR.Zone, gate.zone)
	barrier:SetAttribute(ATTR.RequiredMineSkill, zoneDef.RequiredMineSkill)
	billboard(barrier, `⛏️ {commas(zoneDef.RequiredMineSkill)}`, V2(14, 4), 0, 150)
	pointLight(barrier, palette.Accent, 20, 1.5)

	studs(bounds(model, "PostA", V3(gate.x - 1.5, gate.floor, gate.zMin), V3(gate.x + 1.5, top, gate.zMin + 1.5), GOLD))
	studs(bounds(model, "PostB", V3(gate.x - 1.5, gate.floor, gate.zMax - 1.5), V3(gate.x + 1.5, top, gate.zMax), GOLD))
	local beam = studs(
		bounds(model, "Beam", V3(gate.x - 1.5, beamBottom, gate.zMin), V3(gate.x + 1.5, top, gate.zMax), GOLD)
	) :: Part
	local title = `ZONE {gate.zone}: {string.upper(zoneDef.Name)}`
	surfaceText(beam, Enum.NormalId.Left, title)
	surfaceText(beam, Enum.NormalId.Right, title)
	model.PrimaryPart = barrier
	model.Parent = parent
end

local function buildGeodeSpawns(zoneId: number, parent: Instance)
	local zoneDef = Config.Zones[zoneId]
	local candidates = spawnCandidates[zoneId]
	local count: number = zoneDef.GeodeSpawnCount
	assert(#candidates >= count, `Zone {zoneId} needs {count} geode spawns but the layout only has {#candidates}`)
	local size: number = Config.Mine.GeodeSpawnSize
	for i = 1, count do
		local spot = candidates[i]
		local spawnId = string.format("Z%d_%02d", zoneId, i)
		local p = block(
			parent,
			"GeodeSpawn_" .. spawnId,
			CFrame.new(spot + V3(0, size / 2, 0)),
			V3(size, size, size),
			Config.Zones[zoneId].Palette.Accent,
			Enum.Material.SmoothPlastic
		)
		makeInvisible(p)
		p.CanQuery = false
		if Config.DEBUG_SHOW_MARKERS then
			p.Transparency = 0.7
		end
		p:AddTag(TAGS.GeodeSpawn)
		p:SetAttribute(ATTR.Zone, zoneId)
		p:SetAttribute(ATTR.SpawnId, spawnId)
	end
end

local function buildMineRegions(parent: Instance)
	local regionMin: { Vector3 } = {}
	local regionMax: { Vector3 } = {}
	for _, box in boxes do
		local lo = V3(box.min.X, minFloor(box) - 2, box.min.Y)
		local hi = V3(box.max.X, math.min(maxCeiling(box), TOP), box.max.Y)
		local z = box.zone
		regionMin[z] = if regionMin[z] then regionMin[z]:Min(lo) else lo
		regionMax[z] = if regionMax[z] then regionMax[z]:Max(hi) else hi
	end
	-- Zone borders are the gate planes.
	for _, gate in GATES do
		local before, after = regionMax[gate.zone - 1], regionMin[gate.zone]
		regionMax[gate.zone - 1] = V3(math.min(before.X, gate.x), before.Y, before.Z)
		regionMin[gate.zone] = V3(gate.x, after.Y, after.Z)
	end
	for zoneId = 1, #Config.Zones do
		local p = bounds(
			parent,
			`MineRegion_Zone{zoneId}`,
			regionMin[zoneId],
			regionMax[zoneId],
			Config.Zones[zoneId].Palette.Accent
		) :: Part
		makeInvisible(p)
		p.CanQuery = true
		p:AddTag(TAGS.MineRegion)
		p:SetAttribute(ATTR.Zone, zoneId)
	end
end

--------------------------------------------------------------------------------------------------------------------
-- Surface: ground, hub, mine entrance, camps
--------------------------------------------------------------------------------------------------------------------

local function buildSurface(parent: Instance)
	local surface = Config.Surface
	local half: number = surface.GroundHalfSize
	for i, rect in rectsAroundHole(half, pitMin, pitMax) do
		bounds(
			parent,
			`Ground{i}`,
			V3(rect[1].X, -surface.GroundThickness, rect[1].Y),
			V3(rect[2].X, 0, rect[2].Y),
			surface.GroundColor
		)
	end
	local b: number = surface.BoundaryHalfSize
	local hedgeH, thick = 6, 4
	local sides = {
		{ V3(-b - thick, 0, -b - thick), V3(b + thick, 0, -b) },
		{ V3(-b - thick, 0, b), V3(b + thick, 0, b + thick) },
		{ V3(-b - thick, 0, -b), V3(-b, 0, b) },
		{ V3(b, 0, -b), V3(b + thick, 0, b) },
	}
	for i, side in sides do
		bounds(parent, `Hedge{i}`, side[1], side[2] + V3(0, hedgeH, 0), surface.HedgeColor)
		local wall = bounds(
			parent,
			`BoundaryWall{i}`,
			side[1] + V3(0, hedgeH, 0),
			side[2] + V3(0, surface.BoundaryHeight, 0),
			WHITE
		) :: Part
		wall.Transparency = 1
		wall.CastShadow = false
	end
end

local function buildHub(parent: Instance)
	local hub = Config.Hub
	local pt: number = hub.PlazaThickness
	local plaza = folder("Plaza", parent)
	for i, rect in rectsAroundHole(hub.PlazaHalfSize, pitMin, pitMax) do
		studs(bounds(plaza, `Plaza{i}`, V3(rect[1].X, 0, rect[1].Y), V3(rect[2].X, pt, rect[2].Y), hub.PlazaColor))
	end

	-- Neutral spawn, facing the mine entrance (+X).
	local spawnPos = V3(hub.SpawnPosition.X, pt + 0.5, hub.SpawnPosition.Y)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Enabled = true
	spawn.Duration = 0
	spawn.Size = V3(hub.SpawnSize, 1, hub.SpawnSize)
	spawn.CFrame = CFrame.lookAt(spawnPos, spawnPos + V3(1, 0, 0))
	spawn.Color = SPAWN_COLOR
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	studs(spawn)
	spawn.Parent = parent
	partCount += 1

	-- Shop / feature stands (placeholders), facing the hub center.
	local stands = folder("Stands", parent)
	for _, def in Config.HubStands do
		local model = Instance.new("Model")
		model.Name = "Stand_" .. def.Id
		local pos = V3(def.Position.X, pt, def.Position.Y)
		local cf = CFrame.lookAt(pos, V3(0, pt, 0))
		local counter = studs(block(model, "Counter", cf * CFrame.new(0, 2, 0), V3(10, 4, 4), def.Color))
		block(model, "BackPanel", cf * CFrame.new(0, 5, 3), V3(12, 10, 1), lighten(def.Color, 0.5))
		block(model, "PostL", cf * CFrame.new(-5.5, 5, -2.5), V3(1, 10, 1), WHITE)
		block(model, "PostR", cf * CFrame.new(5.5, 5, -2.5), V3(1, 10, 1), WHITE)
		local roof = studs(block(model, "Roof", cf * CFrame.new(0, 10.5, 0.5), V3(13, 1, 8), def.Color))
		billboard(roof, def.Label, V2(12, 3), 3, 250)
		model.PrimaryPart = counter
		model:AddTag(TAGS.HubStand)
		model:SetAttribute(ATTR.StandId, def.Id)
		model.Parent = stands
	end

	-- Mine entrance: arch + sign over the top of the ramp, rails around the pit.
	local entrance = folder("MineEntrance", parent)
	local archX = pitMin.X - 2
	local postZ = pitMax.Y + 2
	for i, z in { -postZ, postZ } do
		block(entrance, `ArchPost{i}`, CFrame.new(archX, pt + 8, z), V3(2, 16, 2), WOOD)
		local lamp =
			block(entrance, `ArchLamp{i}`, CFrame.new(archX - 1.6, 11, z), V3(1.2, 1.6, 1.2), GOLD, Enum.Material.Neon)
		pointLight(lamp, GOLD, 18, 1.2)
	end
	block(entrance, "ArchBeam", CFrame.new(archX, pt + 16.5, 0), V3(2.5, 2.5, postZ * 2 + 2), WOOD_DARK)
	local signPos = V3(archX, pt + 21, 0)
	local sign = block(
		entrance,
		"MineSign",
		CFrame.lookAt(signPos, signPos - V3(1, 0, 0)),
		V3(18, 6, 1),
		Color3.fromHex("FF8A3D")
	)
	studs(sign)
	surfaceText(sign, Enum.NormalId.Front, "⛏️ MINE")
	surfaceText(sign, Enum.NormalId.Back, "⛏️ MINE")
	sign:AddTag(TAGS.MineEntrance)
	local railH = 3
	bounds(entrance, "RailN", V3(pitMin.X, pt, pitMax.Y), V3(pitMax.X + 1, pt + railH, pitMax.Y + 1), WOOD)
	bounds(entrance, "RailS", V3(pitMin.X, pt, pitMin.Y - 1), V3(pitMax.X + 1, pt + railH, pitMin.Y), WOOD)
	bounds(entrance, "RailE", V3(pitMax.X, pt, pitMin.Y - 1), V3(pitMax.X + 1, pt + railH, pitMax.Y + 1), WOOD)
end

local function buildCamp(campId: number, parent: Instance)
	local camps = Config.Camps
	local count: number = Config.CAMP_COUNT
	local angle = math.rad(camps.RingStartAngle + (campId - 1) * 360 / count)
	local center = V3(math.cos(angle) * camps.RingRadius, 0, math.sin(angle) * camps.RingRadius)
	local cf = CFrame.lookAt(center, V3(0, 0, 0)) -- local -Z (LookVector) faces the hub
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local color: Color3 = Config.CampColors[campId]
	local size: number = camps.PlotSize
	local plotT: number = camps.PlotThickness

	local model = Instance.new("Model")
	model.Name = `Camp{campId}`

	local plot = studs(block(model, "Plot", at(0, plotT / 2, 0), V3(size, plotT, size), lighten(color, 0.55)))
	local edge = size / 2 - 0.6
	studs(block(model, "BorderFront", at(0, 0.5, -edge), V3(size, 1, 1.2), color))
	studs(block(model, "BorderBack", at(0, 0.5, edge), V3(size, 1, 1.2), color))
	studs(block(model, "BorderLeft", at(-edge, 0.5, 0), V3(1.2, 1, size - 2.4), color))
	studs(block(model, "BorderRight", at(edge, 0.5, 0), V3(1.2, 1, size - 2.4), color))

	local pedestals = folder("Pedestals", model)
	local slotSize: Vector3 = camps.PedestalSize
	local columns: number = camps.PedestalColumns
	local spacing: Vector2 = camps.PedestalSpacing
	for slot = 1, Config.PEDESTAL_SLOTS_PER_CAMP do
		local col = (slot - 1) % columns
		local row = (slot - 1) // columns
		local x = (col - (columns - 1) / 2) * spacing.X
		local z = camps.PedestalFirstRowZ + row * spacing.Y
		local p = studs(
			block(
				pedestals,
				string.format("PedestalSlot%02d", slot),
				at(x, plotT + slotSize.Y / 2, z),
				slotSize,
				PEDESTAL_COLOR
			)
		)
		p:AddTag(TAGS.PedestalSlot)
		p:SetAttribute(ATTR.CampId, campId)
		p:SetAttribute(ATTR.SlotIndex, slot)
	end

	local node = studs(
		block(
			model,
			"TrainingNodeSpot",
			at(camps.TrainingNodeLocal.X, plotT + 0.2, camps.TrainingNodeLocal.Y),
			V3(7, 0.4, 7),
			TRAINING_SPOT_COLOR
		)
	)
	node:AddTag(TAGS.TrainingNodeSpot)
	node:SetAttribute(ATTR.CampId, campId)

	local campSpawn = studs(
		block(
			model,
			"CampSpawn",
			at(camps.CampSpawnLocal.X, plotT + 0.2, camps.CampSpawnLocal.Y),
			V3(6, 0.4, 6),
			lighten(color, 0.25)
		)
	)
	campSpawn:AddTag(TAGS.CampSpawn)
	campSpawn:SetAttribute(ATTR.CampId, campId)

	local signZ: number = camps.SignLocalZ
	block(model, "SignPostL", at(-7.5, 6, signZ), V3(1, 12, 1), WOOD)
	block(model, "SignPostR", at(7.5, 6, signZ), V3(1, 12, 1), WOOD)
	local board = studs(block(model, "CampSign", at(0, 12, signZ), V3(16, 4.5, 0.6), color))
	surfaceText(board, Enum.NormalId.Front, Config.CAMP_SIGN_FREE_TEXT, "OwnerGuiFront", "OwnerLabel")
	surfaceText(board, Enum.NormalId.Back, Config.CAMP_SIGN_FREE_TEXT, "OwnerGuiBack", "OwnerLabel")
	board:AddTag(TAGS.CampSign)
	board:SetAttribute(ATTR.CampId, campId)

	model.PrimaryPart = plot
	model:AddTag(TAGS.Camp)
	model:SetAttribute(ATTR.CampId, campId)
	model:SetAttribute(ATTR.OwnerUserId, 0)
	model.Parent = parent
end

--------------------------------------------------------------------------------------------------------------------
-- Build
--------------------------------------------------------------------------------------------------------------------

local rootName: string = Config.ROOT_NAME
local existing = Workspace:FindFirstChild(rootName)
if existing then
	existing:Destroy()
end
-- The default place template's floor and spawn would cover the mine pit / spawn players in the wrong place.
for _, name in { "Baseplate", "SpawnLocation" } do
	local template = Workspace:FindFirstChild(name)
	if template and template:IsA("BasePart") then
		template:Destroy()
	end
end

local root = folder(rootName, Workspace)
root:SetAttribute("BuiltBy", "studio/WorldBuilder.luau")
root:SetAttribute("Seed", SEED)

-- Each section is built unparented and parented in one go, with a yield in between, so Studio stays responsive.
local function section(name: string, build: (Folder) -> ())
	local f = folder(name)
	build(f)
	f.Parent = root
	task.wait()
end

section("Surface", buildSurface)
section("Hub", buildHub)
section("Camps", function(f)
	for campId = 1, Config.CAMP_COUNT do
		buildCamp(campId, f)
	end
end)

local mine = folder("Mine", root)
for zoneId, zoneDef in Config.Zones do
	local zoneFolder = folder(`Zone{zoneId}_{string.gsub(zoneDef.Name, "%s", "")}`)
	zoneFolder:SetAttribute(ATTR.Zone, zoneId)
	local caves = folder("Caves", zoneFolder)
	for _, box in boxes do
		if box.zone == zoneId then
			buildBox(box, caves, zoneDef.Palette)
		end
	end
	local pieces = folder("Centerpieces", zoneFolder)
	for _, piece in CENTERPIECES do
		if piece.zone == zoneId then
			centerpiece(pieces, piece, zoneDef.Palette)
		end
	end
	buildGeodeSpawns(zoneId, folder("GeodeSpawns", zoneFolder))
	zoneFolder.Parent = mine
	task.wait()
end
for zoneId, zoneDef in Config.Zones do
	if zoneDef.RequiredMineSkill > 0 then
		local found = false
		for _, gate in GATES do
			found = found or gate.zone == zoneId
		end
		assert(found, `Zone {zoneId} has a RequiredMineSkill but no gate in the layout`)
	end
end
section("Gates", function(f)
	for _, gate in GATES do
		buildGate(gate, f)
	end
end)
local regions = folder("MineRegions", mine)
buildMineRegions(regions)

local summary = `World built: {partCount} parts, {#boxes} cave boxes`
print(summary)
return summary

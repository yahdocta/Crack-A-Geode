--!strict
-- Crack A Geode — greybox world checker. NOT a runtime script (studio/ is not in default.project.json).
-- Run in Studio Edit mode after studio/WorldBuilder.luau (MCP execute_luau or the command bar).
--
-- 1. Checks the tag/attribute contract from WorldConfig (counts, attribute ranges, duplicates).
-- 2. Measures walking path lengths with PathfindingService: every GeodeSpawn → top of the mine ramp, plus the ramp
--    top → every CampSpawn. Gates are made pass-through only for the measurement (PathfindingModifier).
-- Returns a text report.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((ReplicatedStorage :: any).Shared.Config.WorldConfig:Clone()) :: any
local TAGS = Config.Tags
local ATTR = Config.Attributes

local lines: { string } = {}
local problems = 0
local function log(text: string)
	table.insert(lines, text)
end
local function check(ok: boolean, text: string)
	if not ok then
		problems += 1
	end
	log((if ok then "OK   " else "FAIL ") .. text)
end

local function tagged(tag: string): { Instance }
	return CollectionService:GetTagged(tag)
end

-- 1. Contract ------------------------------------------------------------------------------------------------------
local campCount: number = Config.CAMP_COUNT
local slotCount: number = Config.PEDESTAL_SLOTS_PER_CAMP

local function perCamp(tag: string, expectedPerCamp: number)
	local list = tagged(tag)
	check(#list == campCount * expectedPerCamp, `{tag}: {#list} (expected {campCount * expectedPerCamp})`)
	local seen: { [number]: number } = {}
	for _, inst in list do
		local campId = inst:GetAttribute(ATTR.CampId)
		if type(campId) == "number" then
			seen[campId] = (seen[campId] or 0) + 1
		end
	end
	for campId = 1, campCount do
		check(seen[campId] == expectedPerCamp, `  {tag} CampId {campId}: {seen[campId] or 0}`)
	end
end

perCamp(TAGS.Camp, 1)
perCamp(TAGS.TrainingNodeSpot, 1)
perCamp(TAGS.CampSpawn, 1)
perCamp(TAGS.CampSign, 1)
perCamp(TAGS.PedestalSlot, slotCount)

for _, camp in tagged(TAGS.Camp) do
	check(camp:GetAttribute(ATTR.OwnerUserId) == 0, `  {camp.Name} OwnerUserId = 0`)
end
local slotKeys: { [string]: boolean } = {}
local slotDupes = 0
for _, slot in tagged(TAGS.PedestalSlot) do
	local key = `{slot:GetAttribute(ATTR.CampId)}:{slot:GetAttribute(ATTR.SlotIndex)}`
	if slotKeys[key] then
		slotDupes += 1
	end
	slotKeys[key] = true
end
check(slotDupes == 0, `PedestalSlot (CampId, SlotIndex) unique — {slotDupes} duplicates`)

local stands = tagged(TAGS.HubStand)
check(#stands == #Config.HubStandIds, `HubStand: {#stands} (expected {#Config.HubStandIds})`)
for _, id in Config.HubStandIds do
	local found = 0
	for _, stand in stands do
		if stand:GetAttribute(ATTR.StandId) == id then
			found += 1
		end
	end
	check(found == 1, `  HubStand {id}: {found}`)
end
check(#tagged(TAGS.MineEntrance) == 1, `MineEntrance: {#tagged(TAGS.MineEntrance)}`)

local spawnsByZone: { [number]: { BasePart } } = {}
local spawnIds: { [string]: boolean } = {}
for _, inst in tagged(TAGS.GeodeSpawn) do
	local zoneId = inst:GetAttribute(ATTR.Zone) :: number
	spawnsByZone[zoneId] = spawnsByZone[zoneId] or {}
	table.insert(spawnsByZone[zoneId], inst :: BasePart)
	local spawnId = inst:GetAttribute(ATTR.SpawnId) :: string
	check(not spawnIds[spawnId], `  GeodeSpawn SpawnId {spawnId} unique`)
	spawnIds[spawnId] = true
end
for _, zoneDef in Config.Zones do
	local n = if spawnsByZone[zoneDef.Id] then #spawnsByZone[zoneDef.Id] else 0
	check(n == zoneDef.GeodeSpawnCount, `GeodeSpawn zone {zoneDef.Id}: {n} (expected {zoneDef.GeodeSpawnCount})`)
end

local regions = tagged(TAGS.MineRegion)
check(#regions == #Config.Zones, `MineRegion: {#regions} (expected {#Config.Zones})`)
for _, region in regions do
	local p = region :: BasePart
	check(p.CanQuery and not p.CanCollide and not p.CanTouch, `  {p.Name} Zone {p:GetAttribute(ATTR.Zone)} query-only`)
end
-- Every geode spawn must sit inside its zone's MineRegion.
for zoneId, list in spawnsByZone do
	local inside = 0
	for _, spawnPart in list do
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = regions
		for _, hit in workspace:GetPartBoundsInBox(spawnPart.CFrame, Vector3.one, params) do
			if hit:GetAttribute(ATTR.Zone) == zoneId then
				inside += 1
				break
			end
		end
	end
	check(inside == #list, `  zone {zoneId} spawns inside MineRegion: {inside}/{#list}`)
end

local gates = tagged(TAGS.ZoneGate)
local gated = 0
for _, zoneDef in Config.Zones do
	if zoneDef.RequiredMineSkill > 0 then
		gated += 1
	end
end
check(#gates == gated, `ZoneGate: {#gates} (expected {gated})`)
for _, gate in gates do
	local zoneId = gate:GetAttribute(ATTR.Zone) :: number
	local required = gate:GetAttribute(ATTR.RequiredMineSkill)
	check(
		required == Config.Zones[zoneId].RequiredMineSkill and (gate :: BasePart).CanCollide,
		`  ZoneGate into zone {zoneId}: RequiredMineSkill {required}, solid`
	)
end

local world = workspace:FindFirstChild(Config.ROOT_NAME)
local partTotal = 0
if world then
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			partTotal += 1
		end
	end
end
log(`Parts under Workspace.{Config.ROOT_NAME}: {partTotal}`)

-- 2. Path lengths --------------------------------------------------------------------------------------------------
local modifiers: { Instance } = {}
for _, gate in gates do
	local modifier = Instance.new("PathfindingModifier")
	modifier.PassThrough = true
	modifier.Parent = gate
	table.insert(modifiers, modifier)
end

local function pathLength(from: Vector3, to: Vector3): number?
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local ok = pcall(function()
		path:ComputeAsync(from, to)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local total = 0
	local waypoints = path:GetWaypoints()
	for i = 2, #waypoints do
		total += (waypoints[i].Position - waypoints[i - 1].Position).Magnitude
	end
	return total
end

local pitMin: Vector2 = Config.Mine.PitMin
local rampTop = Vector3.new(pitMin.X - 3, Config.Hub.PlazaThickness + 3, 0)

local campLengths: { number } = {}
for _, campSpawn in tagged(TAGS.CampSpawn) do
	local length = pathLength(rampTop, (campSpawn :: BasePart).Position + Vector3.new(0, 3, 0))
	check(length ~= nil, `  path ramp top → Camp{campSpawn:GetAttribute(ATTR.CampId)}: {length or "none"}`)
	if length then
		table.insert(campLengths, length)
	end
end
table.sort(campLengths)
local campMin, campMax = campLengths[1] or 0, campLengths[#campLengths] or 0
local campSum = 0
for _, length in campLengths do
	campSum += length
end
local campAvg = if #campLengths > 0 then campSum / #campLengths else 0
log(string.format("Ramp top → camp spawn: min %.0f, avg %.0f, max %.0f", campMin, campAvg, campMax))

for _, zoneDef in Config.Zones do
	local deepest, deepestId = 0, "?"
	local failed = 0
	for _, spawnPart in spawnsByZone[zoneDef.Id] or {} do
		local length = pathLength(spawnPart.Position, rampTop)
		if length then
			if length > deepest then
				deepest, deepestId = length, spawnPart:GetAttribute(ATTR.SpawnId) :: string
			end
		else
			failed += 1
		end
	end
	check(failed == 0, `  zone {zoneDef.Id} spawns with a walkable path out: {failed} failed`)
	local target = zoneDef.TargetPathLength
	local avgTotal = deepest + campAvg
	check(
		math.abs(avgTotal - target) <= target * 0.15,
		string.format(
			"Zone %d deepest (%s) → camp: %.0f (camps %.0f–%.0f), target %d ±15%%",
			zoneDef.Id,
			deepestId,
			avgTotal,
			deepest + campMin,
			deepest + campMax,
			target
		)
	)
end

for _, modifier in modifiers do
	modifier:Destroy()
end

log(if problems == 0 then "ALL CHECKS PASSED" else `{problems} CHECK(S) FAILED`)
local report = table.concat(lines, "\n")
print(report)
return report

--!strict
-- Player-list leaderstats: Cash and ⛏️ Mine Skill as abbreviated StringValues ("1.2M"),
-- kept in sync with DataService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FormatNumber = require(Shared.Util.FormatNumber)
local Path = require(Shared.Util.Path)

local DataService = require(script.Parent.DataService)

-- Column order in the player list follows this order.
local STATS: { { label: string, path: Path.Path } } = {
	{ label = "Cash", path = { "Cash" } },
	{ label = "⛏️ Mine Skill", path = { "MineSkill" } },
}

local LeaderstatsService = {}

local function format(value: any): string
	return if type(value) == "number" then FormatNumber.format(value) else "0"
end

local function build(player: Player)
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, stat in STATS do
		local value = Instance.new("StringValue")
		value.Name = stat.label
		value.Value = format(DataService.getValue(player, stat.path))
		value.Parent = folder
	end
	folder.Parent = player
end

local function onChanged(player: Player, path: Path.Path)
	local folder = player:FindFirstChild("leaderstats")
	if folder == nil then
		return
	end
	for _, stat in STATS do
		if Path.overlaps(stat.path, path) then
			local value = folder:FindFirstChild(stat.label)
			if value and value:IsA("StringValue") then
				value.Value = format(DataService.getValue(player, stat.path))
			end
		end
	end
end

function LeaderstatsService.start()
	DataService.ProfileLoaded:Connect(build)
	DataService.Changed:Connect(onChanged)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			build(player)
		end
	end
end

return LeaderstatsService

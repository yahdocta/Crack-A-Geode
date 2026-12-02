--!strict
-- Debug chat commands, authorized on the server:
--   /cash <n>    add n Cash (accepts 1500, 1e6, 1.5M; negative subtracts, clamped at 0)
--   /skill <n>   add n Mine Skill
--   /resetdata   reset your data to the template
-- Allowed in Studio, for the place owner (owning user, or owner of the owning group) and for
-- Config/Debug EXTRA_ADMIN_USER_IDS.
--
-- Uses TextChatService TextChatCommands created on the server (Triggered fires server-side with the sender's
-- TextSource). Falls back to Player.Chatted when the place uses the legacy chat.

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DebugConfig = require(Shared.Config.Debug)
local FormatNumber = require(Shared.Util.FormatNumber)
local Remotes = require(Shared.Remotes)

local DataService = require(script.Parent.DataService)

type Handler = (player: Player, args: { string }) -> string

local DebugCommands = {}

local authCache: { [Player]: boolean } = {}

function DebugCommands.isAuthorized(player: Player): boolean
	local cached = authCache[player]
	if cached ~= nil then
		return cached
	end
	local allowed = false
	if
		(DebugConfig.ALLOW_IN_STUDIO and RunService:IsStudio())
		or table.find(DebugConfig.EXTRA_ADMIN_USER_IDS, player.UserId) ~= nil
	then
		allowed = true
	elseif DebugConfig.ALLOW_PLACE_OWNER then
		if game.CreatorType == Enum.CreatorType.User then
			allowed = player.UserId == game.CreatorId
		elseif game.CreatorType == Enum.CreatorType.Group then
			local ok, info = pcall(function()
				return GroupService:GetGroupInfoAsync(game.CreatorId)
			end)
			if not ok then
				return false -- transient failure: don't cache, retry on the next command
			end
			allowed = type(info) == "table" and info.Owner ~= nil and info.Owner.Id == player.UserId
		end
	end
	authCache[player] = allowed
	return allowed
end

local function addCommand(path: { string }, label: string): Handler
	return function(player, args)
		local amount = if args[1] then FormatNumber.parse(args[1]) else nil
		if amount == nil then
			return `Usage: /{string.lower(label)} <amount>  (e.g. 1500, 1e6, 1.5M)`
		end
		local current = DataService.getValue(player, path)
		if type(current) == "number" then
			amount = math.max(amount, -current) -- negative amounts subtract, but never below 0
		end
		local newValue = DataService.increment(player, path, amount)
		if newValue == nil then
			return "Failed (data not loaded?)"
		end
		return `{label} {if amount >= 0 then "+" else ""}{FormatNumber.format(amount)} → {FormatNumber.format(
			newValue
		)}`
	end
end

local COMMANDS: { [string]: Handler } = {
	cash = addCommand({ "Cash" }, "Cash"),
	skill = addCommand({ "MineSkill" }, "Skill"),
	resetdata = function(player)
		return if DataService.reset(player) then "Data reset to template" else "Failed (data not loaded?)"
	end,
}

-- Parses and runs a chat message. Returns the feedback text, or nil if the message is not a debug command
-- (or the player is not authorized — unauthorized players get no hint that commands exist).
function DebugCommands.execute(player: Player, message: string): string?
	local words = string.split(string.lower(message), " ")
	local first = table.remove(words, 1) or ""
	local name = string.match(first, "^/(%w+)$")
	local handler = if name then COMMANDS[name] else nil
	if handler == nil or not DebugCommands.isAuthorized(player) then
		return nil
	end
	local args = {}
	for _, word in words do
		if word ~= "" then
			table.insert(args, word)
		end
	end
	local result = handler(player, args)
	print(`[DebugCommands] {player.Name}: {message} → {result}`)
	return result
end

local function reply(player: Player, text: string)
	-- TextChannel:DisplaySystemMessage is client-only, so the client shows it (ChatMessages controller).
	Remotes.SystemMessage:fireClient(player, `[Debug] {text}`)
end

local function setupTextChatCommands()
	local folder = Instance.new("Folder")
	folder.Name = "DebugCommands"
	for name in COMMANDS do
		local command = Instance.new("TextChatCommand")
		command.Name = `Debug_{name}`
		command.PrimaryAlias = `/{name}`
		command.AutocompleteVisible = false -- commands replicate to every client; don't advertise them
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			if player then
				local result = DebugCommands.execute(player, text)
				if result then
					reply(player, result)
				end
			end
		end)
		command.Parent = folder
	end
	folder.Parent = TextChatService
end

function DebugCommands.start()
	Players.PlayerRemoving:Connect(function(player)
		authCache[player] = nil
	end)

	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		setupTextChatCommands()
	else
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				local result = DebugCommands.execute(player, message)
				if result then
					reply(player, result)
				end
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end
end

return DebugCommands

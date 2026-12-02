--!strict
-- Owns every player's persistent data (ProfileStore, session-locked).
--
-- Mutate data ONLY through set / increment / reset: each mutation replicates a delta to that player's ClientData
-- and fires DataService.Changed. get() returns the live table for convenience — treat it as read-only.
--
-- In Studio without DataStore access (unpublished place / API access off) ProfileStore automatically uses its
-- in-memory mock store, so play sessions work but nothing is saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataConfig = require(Shared.Config.Data)
local Path = require(Shared.Util.Path)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)

export type PlayerData = DataConfig.PlayerData

type SignalLike<T...> = { Connect: (self: any, listener: (T...) -> ()) -> any }
-- The subset of ProfileStore's Profile we use (the Wally thunk does not re-export the package's types).
type Profile = {
	Data: PlayerData,
	OnSave: SignalLike<()>,
	OnLastSave: SignalLike<"Manual" | "External" | "Shutdown">,
	OnSessionEnd: SignalLike<()>,
	IsActive: (self: Profile) -> boolean,
	Reconcile: (self: Profile) -> (),
	EndSession: (self: Profile) -> (),
	AddUserId: (self: Profile, userId: number) -> (),
}

local store = ProfileStore.New(DataConfig.STORE_NAME, DataConfig.TEMPLATE)

local profiles: { [Player]: Profile } = {}
-- Players whose client has received the snapshot; deltas are only sent to these.
local synced: { [Player]: boolean } = {}
-- Players whose client asked for a snapshot before their profile finished loading.
local snapshotRequested: { [Player]: boolean } = {}
-- os.time() of the last TimePlayed accrual per player.
local timeMarks: { [Player]: number } = {}

local DataService = {
	-- (player, path, newValue, oldValue). Fired after every set/increment, and per top-level key on reset.
	Changed = Signal.new() :: Signal.Signal<Player, Path.Path, any, any>,
	-- (player, data). Fired once the profile is loaded, reconciled and registered.
	ProfileLoaded = Signal.new() :: Signal.Signal<Player, PlayerData>,
}

local function isFiniteNumberOrNonNumber(value: any): boolean
	if type(value) ~= "number" then
		return true
	end
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function sendSnapshot(player: Player, profile: Profile)
	Remotes.DataSnapshot:fireClient(player, profile.Data :: any)
	synced[player] = true
	snapshotRequested[player] = nil
end

local function replicate(player: Player, path: Path.Path, value: any)
	if synced[player] and player.Parent == Players then
		Remotes.DataDelta:fireClient(player, { path = table.clone(path), value = value })
	end
end

local function migrate(data: PlayerData)
	-- Future schema migrations go here, keyed on data.Version (Reconcile already fills missing keys).
	if data.Version < DataConfig.DATA_VERSION then
		data.Version = DataConfig.DATA_VERSION
	end
end

-- Adds play time since the last mark to Stats.TimePlayed (runs on every save, including the final one).
local function accrueTimePlayed(player: Player, profile: Profile)
	local now = os.time()
	local last = timeMarks[player]
	timeMarks[player] = now
	if last == nil then
		return
	end
	local stats = profile.Data.Stats
	local old = stats.TimePlayed
	stats.TimePlayed = old + (now - last)
	local path = { "Stats", "TimePlayed" }
	replicate(player, path, stats.TimePlayed)
	DataService.Changed:Fire(player, path, stats.TimePlayed, old)
end

local function cleanup(player: Player)
	profiles[player] = nil
	synced[player] = nil
	snapshotRequested[player] = nil
	timeMarks[player] = nil
end

local function onPlayerAdded(player: Player)
	local profile: Profile? = store:StartSessionAsync(
		`{DataConfig.KEY_PREFIX}{player.UserId}`,
		{
			Cancel = function()
				return player.Parent ~= Players
			end,
		} :: any
	)

	if profile == nil then
		-- Either the player left mid-load (nothing to do) or the load failed / server is closing.
		if player.Parent == Players then
			player:Kick(DataConfig.KICK_LOAD_FAILED)
		end
		cleanup(player)
		return
	end

	profile:AddUserId(player.UserId) -- GDPR
	profile:Reconcile()
	migrate(profile.Data)

	-- Only kick when the session was ended externally (e.g. another server took the lock), not when we ended it
	-- ourselves (player leaving, reset of the server, shutdown).
	local endedByUs = false
	profile.OnLastSave:Connect(function(reason: string)
		if reason ~= "External" then
			endedByUs = true
		end
	end)
	profile.OnSessionEnd:Connect(function()
		cleanup(player)
		if not endedByUs and not ProfileStore.IsClosing and player.Parent == Players then
			player:Kick(DataConfig.KICK_SESSION_ENDED)
		end
	end)
	profile.OnSave:Connect(function()
		accrueTimePlayed(player, profile)
	end)

	if player.Parent ~= Players then
		-- Left while loading.
		profile:EndSession()
		return
	end

	profiles[player] = profile
	timeMarks[player] = os.time()
	-- Snapshot first, so a failing ProfileLoaded listener can never leave the client waiting.
	if snapshotRequested[player] then
		sendSnapshot(player, profile)
	end
	DataService.ProfileLoaded:Fire(player, profile.Data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		profile:EndSession() -- fires OnSave (TimePlayed) then OnSessionEnd → cleanup
	end
	cleanup(player)
end

-- Returns the live data table (read-only by convention), or nil if not loaded.
function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- Yields until the player's profile is loaded. Returns nil if the player leaves first.
function DataService.waitForData(player: Player): PlayerData?
	while player.Parent == Players do
		local profile = profiles[player]
		if profile then
			return profile.Data
		end
		task.wait()
	end
	return nil
end

function DataService.getValue(player: Player, path: Path.Path): any
	local profile = profiles[player]
	if profile == nil then
		return nil
	end
	return Path.get(profile.Data, path)
end

-- Sets the value at path. Returns false (and warns) if the profile is not loaded or the value is invalid.
function DataService.set(player: Player, path: Path.Path, value: any): boolean
	local profile = profiles[player]
	if profile == nil then
		warn(`[DataService] set({Path.toString(path)}) ignored: {player.Name} has no loaded profile`)
		return false
	end
	if #path == 0 then
		warn("[DataService] set with empty path ignored (use reset)")
		return false
	end
	if not isFiniteNumberOrNonNumber(value) then
		warn(`[DataService] set({Path.toString(path)}) rejected non-finite number {value}`)
		return false
	end
	local stored = Path.deepCopy(value)
	local old = Path.set(profile.Data, path, stored)
	replicate(player, path, stored)
	DataService.Changed:Fire(player, path, stored, old)
	return true
end

-- Adds amount to the number at path. Returns the new value, or nil on failure.
function DataService.increment(player: Player, path: Path.Path, amount: number): number?
	local current = DataService.getValue(player, path)
	if type(current) ~= "number" then
		warn(`[DataService] increment({Path.toString(path)}) failed: value is {typeof(current)}, not number`)
		return nil
	end
	local newValue = current + amount
	if DataService.set(player, path, newValue) then
		return newValue
	end
	return nil
end

-- Resets the player's data to the template (keeps the session). Re-sends the full snapshot.
function DataService.reset(player: Player): boolean
	local profile = profiles[player]
	if profile == nil then
		return false
	end
	local old = profile.Data
	profile.Data = Path.deepCopy(DataConfig.TEMPLATE) :: any
	timeMarks[player] = os.time()
	if synced[player] then
		sendSnapshot(player, profile)
	end
	for key, value in profile.Data :: any do
		DataService.Changed:Fire(player, { key }, value, (old :: any)[key])
	end
	return true
end

function DataService.start()
	Remotes.DataRequestSnapshot:onServerEvent(function(player: Player)
		if player.Parent ~= Players then
			return -- arrived after PlayerRemoving cleanup; don't leak snapshotRequested
		end
		if synced[player] then
			return -- already has it; ignore repeats (no client-triggered resend spam)
		end
		local profile = profiles[player]
		if profile then
			sendSnapshot(player, profile)
		else
			snapshotRequested[player] = true
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- ProfileStore also binds to close and saves every active profile; ending sessions here as well makes the
	-- shutdown path explicit and fires our OnSave hooks (TimePlayed) before the final save.
	game:BindToClose(function()
		for player, profile in profiles do
			if profile:IsActive() then
				profile:EndSession()
			end
			cleanup(player)
		end
	end)
end

return DataService

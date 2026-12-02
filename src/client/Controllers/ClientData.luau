--!strict
-- Read-only client replica of the local player's data (snapshot + delta sync from DataService).
--
--   ClientData.waitForReady()          yields until the first snapshot arrived
--   ClientData.isReady()
--   ClientData.get({"Cash"})           current value (tables are returned as copies)
--   ClientData.getData()               typed copy of the whole PlayerData, or nil before the snapshot
--   ClientData.observe(path, fn)       fn(value) now (if ready) and whenever that path, a parent or a child changes;
--                                      returns a disconnect function. Ideal for Fusion: observe → Value:set().
--   ClientData.Changed                 Signal (path, value) for every applied change; path {} = full snapshot
--   ClientData.Ready                   Signal fired once with the first snapshot
--
-- The client never writes data; changes come only from the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataConfig = require(Shared.Config.Data)
local Path = require(Shared.Util.Path)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)

type Observer = { path: Path.Path, callback: (any) -> () }

local data: { [string]: any }? = nil
local observers: { Observer } = {}
local started = false

local ClientData = {
	Changed = Signal.new() :: Signal.Signal<Path.Path, any>,
	Ready = Signal.new() :: Signal.Signal<()>,
}

local function read(path: Path.Path): any
	if data == nil then
		return nil
	end
	return Path.deepCopy(Path.get(data, path))
end

local function notify(changedPath: Path.Path)
	for _, observer in table.clone(observers) do
		if Path.overlaps(observer.path, changedPath) then
			task.spawn(observer.callback, read(observer.path))
		end
	end
	ClientData.Changed:Fire(table.clone(changedPath), read(changedPath))
end

local function onSnapshot(snapshot: { [string]: any })
	local wasReady = data ~= nil
	data = snapshot
	notify({})
	if not wasReady then
		ClientData.Ready:Fire()
	end
end

local function onDelta(delta: Remotes.DataDelta)
	if data == nil then
		return -- deltas before the snapshot are covered by the snapshot itself
	end
	if type(delta) ~= "table" or not Path.isValid(delta.path) or #delta.path == 0 then
		warn("[ClientData] ignored malformed delta")
		return
	end
	local ok, err = pcall(Path.set, data, delta.path, delta.value)
	if not ok then
		warn(`[ClientData] failed to apply delta {Path.toString(delta.path)}: {err}`)
		return
	end
	notify(delta.path)
end

function ClientData.isReady(): boolean
	return data ~= nil
end

function ClientData.waitForReady()
	if data == nil then
		ClientData.Ready:Wait()
	end
end

function ClientData.get(path: Path.Path): any
	return read(path)
end

function ClientData.getData(): DataConfig.PlayerData?
	return read({}) :: DataConfig.PlayerData?
end

function ClientData.observe(path: Path.Path, callback: (any) -> ()): () -> ()
	local observer: Observer = { path = table.clone(path), callback = callback }
	table.insert(observers, observer)
	if data ~= nil then
		task.spawn(callback, read(path))
	end
	return function()
		local index = table.find(observers, observer)
		if index then
			table.remove(observers, index)
		end
	end
end

function ClientData.start()
	if started then
		return
	end
	started = true
	Remotes.DataSnapshot:onClientEvent(onSnapshot)
	Remotes.DataDelta:onClientEvent(onDelta)
	Remotes.DataRequestSnapshot:fireServer()
end

return ClientData

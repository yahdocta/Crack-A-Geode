--!strict
-- The ONE place remotes are declared. Never create RemoteEvents/RemoteFunctions anywhere else.
--
-- The server calls Remotes.init() once at startup; it creates every declared remote under
-- ReplicatedStorage.Remotes. Clients lazily WaitForChild the instances on first use.
--
-- Wrappers are typed per direction:
--   ServerToClient<T...>  server: fireClient / fireAllClients    client: onClientEvent
--   ClientToServer<T...>  client: fireServer                     server: onServerEvent (args arrive as unknown —
--                                                                         ALWAYS validate, clients are untrusted)
--   ClientToServerFunction<Ret...>  client: invokeServer(...)   server: setCallback(fn(player, ...unknown))
--
-- To add a remote: add an entry to the Remotes table at the bottom with the right constructor and type cast.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"
local WAIT_WARN_SECONDS = 10

export type ServerToClient<T...> = {
	name: string,
	fireClient: (self: ServerToClient<T...>, player: Player, T...) -> (),
	fireAllClients: (self: ServerToClient<T...>, T...) -> (),
	onClientEvent: (self: ServerToClient<T...>, callback: (T...) -> ()) -> RBXScriptConnection,
}

export type ClientToServer<T...> = {
	name: string,
	fireServer: (self: ClientToServer<T...>, T...) -> (),
	onServerEvent: (self: ClientToServer<T...>, callback: (player: Player, ...unknown) -> ()) -> RBXScriptConnection,
}

export type ClientToServerFunction<Ret...> = {
	name: string,
	invokeServer: (self: ClientToServerFunction<Ret...>, ...any) -> Ret...,
	setCallback: (self: ClientToServerFunction<Ret...>, callback: (player: Player, ...unknown) -> Ret...) -> (),
}

type ClassName = "RemoteEvent" | "RemoteFunction"

local declared: { [string]: ClassName } = {}
local cache: { [string]: Instance } = {}
local initialized = false

local function getFolder(): Instance
	if RunService:IsServer() then
		assert(initialized, "Remotes.init() must be called on the server before using remotes")
		return ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Instance
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, WAIT_WARN_SECONDS)
	if folder == nil then
		warn(`[Remotes] still waiting for ReplicatedStorage.{FOLDER_NAME}`)
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	end
	return folder :: Instance
end

local function getInstance(name: string): Instance
	local cached = cache[name]
	if cached then
		return cached
	end
	local folder = getFolder()
	local instance = folder:FindFirstChild(name)
	if instance == nil and RunService:IsClient() then
		instance = folder:WaitForChild(name, WAIT_WARN_SECONDS)
		if instance == nil then
			warn(`[Remotes] still waiting for remote '{name}'`)
			instance = folder:WaitForChild(name)
		end
	end
	assert(instance, `[Remotes] remote '{name}' does not exist`)
	cache[name] = instance
	return instance
end

local function event(name: string): RemoteEvent
	return getInstance(name) :: RemoteEvent
end

local function func(name: string): RemoteFunction
	return getInstance(name) :: RemoteFunction
end

local function declare(name: string, className: ClassName)
	assert(declared[name] == nil, `[Remotes] duplicate remote name '{name}'`)
	declared[name] = className
end

local function serverToClient(name: string): any
	declare(name, "RemoteEvent")
	return table.freeze({
		name = name,
		fireClient = function(_, player: Player, ...: any)
			event(name):FireClient(player, ...)
		end,
		fireAllClients = function(_, ...: any)
			event(name):FireAllClients(...)
		end,
		onClientEvent = function(_, callback: (...any) -> ())
			return event(name).OnClientEvent:Connect(callback)
		end,
	})
end

local function clientToServer(name: string): any
	declare(name, "RemoteEvent")
	return table.freeze({
		name = name,
		fireServer = function(_, ...: any)
			event(name):FireServer(...)
		end,
		onServerEvent = function(_, callback: (Player, ...any) -> ())
			return event(name).OnServerEvent:Connect(callback)
		end,
	})
end

local function clientToServerFunction(name: string): any
	declare(name, "RemoteFunction")
	return table.freeze({
		name = name,
		invokeServer = function(_, ...: any)
			return func(name):InvokeServer(...)
		end,
		setCallback = function(_, callback: (Player, ...any) -> ...any)
			func(name).OnServerInvoke = callback
		end,
	})
end

-- Server only: create every declared remote. Safe to call more than once.
local function init()
	assert(RunService:IsServer(), "Remotes.init() is server-only")
	if initialized then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end
	assert(folder, "unreachable")
	for name, className in declared do
		local existing = folder:FindFirstChild(name)
		if existing and existing.ClassName ~= className then
			existing:Destroy()
			existing = nil
		end
		if existing == nil then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
	initialized = true
end

-- Delta payload: path into the player's data and the new value at that path.
export type DataDelta = { path: { string }, value: any }

local Remotes = {
	-- Full player data. Sent once after the client requests it and the profile is loaded, and again on reset.
	DataSnapshot = serverToClient("DataSnapshot") :: ServerToClient<{ [string]: any }>,
	-- A single changed path. Only sent after the snapshot, in order.
	DataDelta = serverToClient("DataDelta") :: ServerToClient<DataDelta>,
	-- Client → server intent: "my ClientData is listening, send me my snapshot".
	DataRequestSnapshot = clientToServer("DataRequestSnapshot") :: ClientToServer<()>,
	-- Server → client system line for the chat window (e.g. debug command feedback).
	SystemMessage = serverToClient("SystemMessage") :: ServerToClient<string>,

	init = init,
}

-- Silence "unused" for the function constructor until the first RemoteFunction is declared.
local _ = clientToServerFunction

return Remotes

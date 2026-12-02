--!strict
-- Minimal typed signal. Each handler runs in its own thread via task.spawn (in connection order, synchronously
-- until it yields), so an erroring handler never breaks the code that fired the signal or other handlers.

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Wait: (self: Signal<T...>) -> T...,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

type Handler = {
	fn: (...any) -> (),
	connection: Connection,
}

-- task.spawn in Roblox; plain coroutines under Lune (no `task` global there) so the Lune specs can run this module.
local spawnHandler: (fn: (...any) -> (), ...any) -> () = if task
	then function(fn, ...)
		task.spawn(fn, ...)
	end
	else function(fn, ...)
		local ok, err = coroutine.resume(coroutine.create(fn), ...)
		if not ok then
			print(`[Signal] handler error: {err}`)
		end
	end

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { Handler } = {}

	local self = {}

	function self.Connect(_: any, fn: (...any) -> ()): Connection
		local connection = { Connected = true } :: any
		local entry: Handler = { fn = fn, connection = connection }
		function connection.Disconnect(conn: Connection)
			if not conn.Connected then
				return
			end
			conn.Connected = false
			local index = table.find(handlers, entry)
			if index then
				table.remove(handlers, index)
			end
		end
		table.insert(handlers, entry)
		return connection
	end

	function self.Once(signal: any, fn: (...any) -> ()): Connection
		local connection: Connection
		connection = signal:Connect(function(...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end

	function self.Wait(signal: any): ...any
		local thread = coroutine.running()
		signal:Once(function(...)
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end

	function self.Fire(_: any, ...: any)
		-- Copy so handlers can disconnect/connect while firing.
		local snapshot = table.clone(handlers)
		for _, entry in snapshot do
			if entry.connection.Connected then
				spawnHandler(entry.fn, ...)
			end
		end
	end

	function self.DisconnectAll(_: any)
		for _, entry in table.clone(handlers) do
			entry.connection:Disconnect()
		end
	end

	return (self :: any) :: Signal<T...>
end

return Signal

--!strict
-- Minimal typed signal. Handlers run synchronously in connection order (errors propagate to the caller of fire).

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
				entry.fn(...)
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

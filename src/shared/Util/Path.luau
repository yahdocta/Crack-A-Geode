--!strict
-- Helpers for addressing nested data with a path array, e.g. {"Stats", "GeodesMined"}.
-- Shared by DataService (server) and ClientData (client) so both sides resolve paths identically.

export type Path = { string }

local Path = {}

-- Returns the value at path, or nil if any segment is missing. An empty path returns root.
function Path.get(root: any, path: Path): any
	local node = root
	for _, key in path do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return node
end

-- Sets the value at path. Every parent segment must already exist and be a table. Returns the old value.
function Path.set(root: any, path: Path, value: any): any
	assert(#path > 0, "Path.set: path must not be empty")
	local parent = root
	for i = 1, #path - 1 do
		parent = parent[path[i]]
		if type(parent) ~= "table" then
			error(`Path.set: '{Path.toString(path)}' has no table at segment '{path[i]}'`, 2)
		end
	end
	local key = path[#path]
	local old = parent[key]
	parent[key] = value
	return old
end

function Path.toString(path: Path): string
	return table.concat(path, ".")
end

-- True if a is a prefix of b (or equal). {"Stats"} is a prefix of {"Stats", "GeodesMined"}.
function Path.isPrefix(a: Path, b: Path): boolean
	if #a > #b then
		return false
	end
	for i, key in a do
		if b[i] ~= key then
			return false
		end
	end
	return true
end

-- True if one path is a prefix of the other, i.e. a change at one affects the value seen at the other.
function Path.overlaps(a: Path, b: Path): boolean
	return Path.isPrefix(a, b) or Path.isPrefix(b, a)
end

function Path.isValid(path: unknown): boolean
	if type(path) ~= "table" then
		return false
	end
	for i, key in path :: { [any]: any } do
		if type(i) ~= "number" or type(key) ~= "string" then
			return false
		end
	end
	return true
end

function Path.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value :: any do
		copy[k] = Path.deepCopy(v)
	end
	return copy :: any
end

return Path

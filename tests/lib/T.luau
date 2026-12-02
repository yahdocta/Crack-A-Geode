--!strict
-- Tiny assertion helper for Lune specs. Collects failures; finish() exits non-zero if any failed.

local process = require("@lune/process")

local T = {}

local passed = 0
local failures: { string } = {}
local currentGroup = ""

function T.describe(name: string, fn: () -> ())
	currentGroup = name
	local ok, err = pcall(fn)
	if not ok then
		table.insert(failures, `[{name}] errored: {err}`)
	end
	currentGroup = ""
end

function T.eq(actual: any, expected: any, label: string?)
	if actual == expected then
		passed += 1
	else
		local where = debug.info(2, "l")
		table.insert(
			failures,
			`[{currentGroup}] line {where}{if label then " (" .. label .. ")" else ""}: expected {tostring(expected)}, got {tostring(
				actual
			)}`
		)
	end
end

function T.ok(condition: any, label: string)
	T.eq(not not condition, true, label)
end

function T.finish(): number
	for _, failure in failures do
		print("FAIL " .. failure)
	end
	print(`{passed} passed, {#failures} failed`)
	if #failures > 0 then
		process.exit(1)
	end
	return #failures
end

return T

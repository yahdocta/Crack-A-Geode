--!strict
-- Run: ~/.rokit/bin/lune.exe run tests/Path.spec.luau

local Path = require("../src/shared/Util/Path")
local Signal = require("../src/shared/Util/Signal")
local T = require("./lib/T")

T.describe("Path.get / Path.set", function()
	local data = { Cash = 5, Stats = { GeodesMined = 2 } }
	T.eq(Path.get(data, { "Cash" }), 5)
	T.eq(Path.get(data, { "Stats", "GeodesMined" }), 2)
	T.eq(Path.get(data, { "Stats", "Missing" }), nil)
	T.eq(Path.get(data, { "Cash", "Deeper" }), nil)
	T.eq(Path.get(data, {}), data)
	T.eq(Path.set(data, { "Cash" }, 10), 5)
	T.eq(data.Cash, 10)
	T.eq(Path.set(data, { "Stats", "GeodesMined" }, 3), 2)
	T.eq(data.Stats.GeodesMined, 3)
	T.ok(not pcall(Path.set, data, { "Nope", "X" }, 1), "set through missing parent errors")
	T.ok(not pcall(Path.set, data, {}, 1), "empty path errors")
end)

T.describe("Path helpers", function()
	T.eq(Path.toString({ "Stats", "TimePlayed" }), "Stats.TimePlayed")
	T.ok(Path.isPrefix({ "Stats" }, { "Stats", "X" }), "prefix")
	T.ok(not Path.isPrefix({ "Stats", "X" }, { "Stats" }), "longer is not prefix")
	T.ok(Path.overlaps({ "Stats", "X" }, { "Stats" }), "overlap either way")
	T.ok(not Path.overlaps({ "Cash" }, { "Stats" }), "no overlap")
	T.ok(Path.overlaps({}, { "Cash" }), "root overlaps everything")
	T.ok(Path.isValid({ "a", "b" }), "valid")
	T.ok(not Path.isValid({ "a", 1 }), "number segment invalid")
	T.ok(not Path.isValid("Cash"), "string invalid")
	local src = { a = { b = 1 } }
	local copy = Path.deepCopy(src)
	copy.a.b = 2
	T.eq(src.a.b, 1)
end)

T.describe("Signal", function()
	local s = Signal.new()
	local got = {}
	local c = s:Connect(function(v)
		table.insert(got, v)
	end)
	s:Once(function(v)
		table.insert(got, "once" .. tostring(v))
	end)
	s:Fire(1)
	s:Fire(2)
	c:Disconnect()
	s:Fire(3)
	T.eq(table.concat(got, ","), "1,once1,2")
	T.eq(c.Connected, false)

	-- An erroring handler must not stop later handlers or the caller of Fire.
	local s2 = Signal.new()
	local reached = false
	s2:Connect(function()
		error("boom (expected in test)")
	end)
	s2:Connect(function()
		reached = true
	end)
	T.ok(pcall(s2.Fire, s2), "Fire does not throw")
	T.ok(reached, "later handler still runs")
end)

return T.finish()

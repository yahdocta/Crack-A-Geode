--!strict
-- Run: ~/.rokit/bin/lune.exe run tests/FormatNumber.spec.luau   (or tests/run.luau for all specs)

local FormatNumber = require("../src/shared/Util/FormatNumber")
local Numbers = require("../src/shared/Config/Numbers")
local T = require("./lib/T")

local f = FormatNumber.format

T.describe("FormatNumber.format", function()
	T.eq(f(0), "0")
	T.eq(f(-0), "0")
	T.eq(f(0.5), "0")
	T.eq(f(1), "1")
	T.eq(f(7.9), "7")
	T.eq(f(999), "999")
	T.eq(f(999.99), "999")
	T.eq(f(1000), "1K")
	T.eq(f(1234), "1.23K")
	T.eq(f(1500), "1.5K")
	T.eq(f(12345), "12.3K")
	T.eq(f(123456), "123K")
	T.eq(f(999999), "999K")
	T.eq(f(1e6), "1M")
	T.eq(f(1.5e6), "1.5M")
	T.eq(f(1.15e6), "1.15M")
	T.eq(f(2.5e9), "2.5B")
	T.eq(f(1e12), "1T")
	T.eq(f(1e15), "1Qa")
	T.eq(f(1e18), "1Qi")
	T.eq(f(4.56e21), "4.56Sx")
	T.eq(f(1e33), "1Dc")
	T.eq(f(-1234), "-1.23K")
	T.eq(f(-5), "-5")
	T.eq(f(-0.5), "0")
end)

T.describe("FormatNumber.format edge cases", function()
	T.eq(f(0 / 0), "NaN")
	T.eq(f(math.huge), "∞")
	T.eq(f(-math.huge), "-∞")
	-- Every power of 1000 maps to its suffix exactly (guards against log10 float error).
	for i, suffix in Numbers.SUFFIXES do
		T.eq(f(1000 ^ i), "1" .. suffix)
		T.eq(f(1000 ^ (i + 1) * 0.999999), "999" .. suffix)
	end
	-- Beyond the suffix list → scientific.
	local last = #Numbers.SUFFIXES
	T.eq(f(1000 ^ (last + 1)), `1e{(last + 1) * 3}`)
	T.eq(f(1.234e100), "1.23e100")
	T.eq(f(-1.5e200), "-1.5e200")
	T.eq(f(1.7976931348623157e308), "1.79e308")
end)

T.describe("FormatNumber.parse", function()
	T.eq(FormatNumber.parse("1500"), 1500)
	T.eq(FormatNumber.parse("1e6"), 1e6)
	T.eq(FormatNumber.parse(" 2.5e3 "), 2500)
	T.eq(FormatNumber.parse("1.5M"), 1.5e6)
	T.eq(FormatNumber.parse("1.5m"), 1.5e6)
	T.eq(FormatNumber.parse("-2K"), -2000)
	T.eq(FormatNumber.parse("3qa"), 3e15)
	T.eq(FormatNumber.parse("abc"), nil)
	T.eq(FormatNumber.parse(""), nil)
	T.eq(FormatNumber.parse("1e999"), nil)
	T.eq(FormatNumber.parse("5Zz"), nil)
end)

return T.finish()

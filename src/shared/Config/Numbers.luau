--!strict
-- Big-number display settings used by Util/FormatNumber.
-- SUFFIXES[i] is the suffix for 1000^i (K = 1e3, M = 1e6, ...). Values beyond the last suffix fall back to
-- scientific notation (e.g. "1.23e96").

local SUFFIXES: { string } = {
	"K", -- 1e3
	"M", -- 1e6
	"B", -- 1e9
	"T", -- 1e12
	"Qa", -- 1e15
	"Qi", -- 1e18
	"Sx", -- 1e21
	"Sp", -- 1e24
	"Oc", -- 1e27
	"No", -- 1e30
	"Dc", -- 1e33
	"Ud", -- 1e36
	"Dd", -- 1e39
	"Td", -- 1e42
	"Qad", -- 1e45
	"Qid", -- 1e48
	"Sxd", -- 1e51
	"Spd", -- 1e54
	"Ocd", -- 1e57
	"Nod", -- 1e60
	"Vg", -- 1e63
	"Uvg", -- 1e66
	"Dvg", -- 1e69
	"Tvg", -- 1e72
	"Qavg", -- 1e75
	"Qivg", -- 1e78
	"Sxvg", -- 1e81
	"Spvg", -- 1e84
	"Ocvg", -- 1e87
	"Novg", -- 1e90
	"Tg", -- 1e93
}
table.freeze(SUFFIXES)

return table.freeze({
	SUFFIXES = SUFFIXES,
	-- Significant digits shown for abbreviated values (3 → "1.23K", "12.3K", "123K").
	SIGNIFICANT_DIGITS = 3,
	-- Decimal places for the mantissa in scientific fallback ("1.23e96").
	SCIENTIFIC_DECIMALS = 2,
})

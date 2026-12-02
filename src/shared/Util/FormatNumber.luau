--!strict
-- Abbreviated big-number formatting: 999 → "999", 1234 → "1.23K", 12345 → "12.3K", 1.5e6 → "1.5M".
-- Values are truncated (never rounded up) so 999999 shows "999K", not "1000K".
-- Beyond the last suffix in Config/Numbers it falls back to scientific notation ("1.23e96").
-- Uses require-by-string so it also runs under Lune (tests/FormatNumber.spec.luau).

local Numbers = require("../Config/Numbers")

local FormatNumber = {}

local SUFFIXES = Numbers.SUFFIXES
local SIG = Numbers.SIGNIFICANT_DIGITS

-- Truncate toward zero to `decimals` places. The small epsilon absorbs float error (1.15 * 100 = 114.999...).
local function truncate(value: number, decimals: number): number
	local scale = 10 ^ decimals
	return math.floor(value * scale + 1e-7) / scale
end

local function trimZeros(text: string): string
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text
end

local function fixed(value: number, decimals: number): string
	return trimZeros(string.format(`%.{decimals}f`, truncate(value, decimals)))
end

local function scientific(abs: number): string
	local exponent = math.floor(math.log10(abs))
	local mantissa = abs / 10 ^ exponent
	-- Correct log10 float error at exact powers of ten.
	if mantissa >= 10 then
		mantissa /= 10
		exponent += 1
	elseif mantissa < 1 then
		mantissa *= 10
		exponent -= 1
	end
	return `{fixed(mantissa, Numbers.SCIENTIFIC_DECIMALS)}e{exponent}`
end

-- Format a number for display. Safe for 0, negatives, NaN and ±infinity.
function FormatNumber.format(value: number): string
	if value ~= value then
		return "NaN"
	elseif value == math.huge then
		return "∞"
	elseif value == -math.huge then
		return "-∞"
	end

	local sign = if value < 0 then "-" else ""
	local abs = math.abs(value)

	if abs < 1000 then
		local whole = math.floor(abs)
		if whole == 0 then
			return "0"
		end
		return sign .. string.format("%d", whole)
	end

	local tier = math.floor(math.log10(abs) / 3)
	-- Correct log10 float error near tier boundaries.
	if abs < 1000 ^ tier then
		tier -= 1
	elseif abs >= 1000 ^ (tier + 1) then
		tier += 1
	end

	if tier > #SUFFIXES then
		return sign .. scientific(abs)
	end

	local scaled = abs / 1000 ^ tier
	local integerDigits = if scaled >= 100 then 3 elseif scaled >= 10 then 2 else 1
	local decimals = math.max(SIG - integerDigits, 0)
	return sign .. fixed(scaled, decimals) .. SUFFIXES[tier]
end

-- Parse user input such as "1500", "1e6", "1.5M" or "-2.5K" (suffixes are case-insensitive).
-- Returns nil for invalid or non-finite input.
function FormatNumber.parse(text: string): number?
	local trimmed = string.match(text, "^%s*(.-)%s*$") or text
	local plain = tonumber(trimmed)
	if plain == nil then
		local numberPart, suffix = string.match(trimmed, "^([%-%+]?[%d%.]+)(%a+)$")
		if numberPart and suffix then
			local base = tonumber(numberPart)
			local lower = string.lower(suffix)
			for i, candidate in SUFFIXES do
				if string.lower(candidate) == lower and base then
					plain = base * 1000 ^ i
					break
				end
			end
		end
	end
	if plain == nil or plain ~= plain or plain == math.huge or plain == -math.huge then
		return nil
	end
	return plain
end

return FormatNumber

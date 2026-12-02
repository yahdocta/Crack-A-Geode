--!strict
-- Runs every tests/*.spec.luau in its own Lune process.
-- Usage (from repo root): ~/.rokit/bin/lune.exe run tests/run.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local failed = 0
for _, name in fs.readDir("tests") do
	if string.match(name, "%.spec%.luau$") then
		local result = process.exec(process.args[1] or "lune", { "run", "tests/" .. name })
		print(`== {name}: {string.gsub(result.stdout, "%s+$", "")}`)
		if not result.ok then
			failed += 1
			print(result.stderr)
		end
	end
end

if failed > 0 then
	print(`{failed} spec file(s) failed`)
	process.exit(1)
end
print("All specs passed")

--!strict
-- Server entry point. Creates remotes, then starts services in dependency order.
-- Each service module exposes start(); add new services to SERVICES in the order they must start.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local Services = script:WaitForChild("Services")

local SERVICES: { ModuleScript } = {
	Services:WaitForChild("DataService") :: ModuleScript, -- first: everything else reads player data
	Services:WaitForChild("LeaderstatsService") :: ModuleScript,
	Services:WaitForChild("DebugCommands") :: ModuleScript,
}

Remotes.init()

for _, moduleScript in SERVICES do
	local service = (require :: any)(moduleScript)
	local ok, err = pcall(service.start)
	if not ok then
		warn(`[Server] {moduleScript.Name}.start() failed: {err}`)
	end
end

print("[CrackAGeode] Server started")

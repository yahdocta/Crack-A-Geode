--!strict
-- Client entry point. Starts controllers in order; each controller module exposes start().

local Controllers = script:WaitForChild("Controllers")

local CONTROLLERS: { ModuleScript } = {
	Controllers:WaitForChild("ClientData") :: ModuleScript, -- first: UI binds to it
	Controllers:WaitForChild("ChatMessages") :: ModuleScript,
	Controllers:WaitForChild("UIController") :: ModuleScript, -- HUD + windows (observes ClientData)
}

for _, moduleScript in CONTROLLERS do
	local controller = (require :: any)(moduleScript)
	local ok, err = pcall(controller.start)
	if not ok then
		warn(`[Client] {moduleScript.Name}.start() failed: {err}`)
	end
end

print("[CrackAGeode] Client started")

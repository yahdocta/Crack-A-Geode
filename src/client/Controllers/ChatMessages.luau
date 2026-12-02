--!strict
-- Shows server-sent system lines (Remotes.SystemMessage) in the local chat window.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local ChatMessages = {}

local function display(text: string)
	if type(text) ~= "string" then
		return
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		general:DisplaySystemMessage(text)
	else
		print(text)
	end
end

function ChatMessages.start()
	Remotes.SystemMessage:onClientEvent(display)
end

return ChatMessages

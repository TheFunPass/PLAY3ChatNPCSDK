--[[
	PromptBinder.lua (PLAY3 SDK)
	Auto-attaches ProximityPrompts to NPCs defined in Config.NPCs
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Play3Root = ReplicatedStorage:WaitForChild("PLAY3_MODULES")
local ServerRoot = Play3Root:WaitForChild("Server")
local Config = require(Play3Root:WaitForChild("Config"))

local Binder = {}

-- Parse instance path string to get actual instance
local function getInstanceFromPath(pathStr)
	local parts = string.split(pathStr, ".")
	local current = game

	for i, part in ipairs(parts) do
		if i == 1 then
			-- Skip "game" as we already start from game
			if part ~= "game" then
				current = current:FindFirstChild(part)
			end
		else
			if current then
				current = current:FindFirstChild(part)
			end
		end
	end

	return current
end

local function getHead(m)
	local head = m:FindFirstChild("Head")
	if head and head:IsA("BasePart") then return head end

	for _, n in ipairs({"UpperTorso", "Torso"}) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then return p end
	end

	local best
	local by = -1e9
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Position.Y > by then
			by = d.Position.Y
			best = d
		end
	end

	return best or m.PrimaryPart
end

-- Returns NPC config by name
function Binder.getNPCConfig(npcName)
	for _, npc in ipairs(Config.NPCs) do
		if npc.name == npcName then
			return npc
		end
	end
	return nil
end

-- onTriggered: function(player: Player, npcName: string)
function Binder.bindAll(onTriggered)
	if not Config.NPCs or #Config.NPCs == 0 then
		warn("[PLAY3 PromptBinder] No NPCs defined in Config.NPCs")
		return
	end

	for _, npcData in ipairs(Config.NPCs) do
		local mdl = getInstanceFromPath(npcData.path)

		if mdl and mdl:IsA("Model") then
			local head = getHead(mdl)
			if head then
				local prox = head:FindFirstChildOfClass("ProximityPrompt")
				if not prox then
					prox = Instance.new("ProximityPrompt")
					prox.Parent = head
				end

				prox.Name = "PLAY3_TalkPrompt"
				prox.ActionText = Config.Prompt.Action or "Talk"
				prox.ObjectText = Config.Prompt.Object or ""
				prox.HoldDuration = Config.Prompt.Hold or 0
				prox.MaxActivationDistance = Config.Prompt.Distance or 8
				prox.RequiresLineOfSight = Config.Prompt.LOS or false
				prox.Enabled = true
				prox.UIOffset = Vector2.new(0, -80)

				prox.Triggered:Connect(function(plr)
					onTriggered(plr, npcData.name)
				end)

				print("[PLAY3 PromptBinder] Bound prompt to:", npcData.name)
			else
				warn("[PLAY3 PromptBinder] No head found for:", npcData.name)
			end
		else
			warn("[PLAY3 PromptBinder] Model not found at:", npcData.path)
		end
	end

	print("[PLAY3 PromptBinder] Prompts attached for configured NPCs.")
end

return Binder

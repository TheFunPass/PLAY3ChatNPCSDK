--[[
	PLAY3 Chat NPC Server (SDK)
	Uses Config.NPCs for NPC definitions
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

-- Module roots
local Play3Root = ReplicatedStorage:WaitForChild("PLAY3_MODULES")
local ServerRoot = Play3Root:WaitForChild("Server")
local SharedRoot = Play3Root:WaitForChild("Shared")

-- Require modules
local Config = require(Play3Root:WaitForChild("Config"))
local Remotes = require(SharedRoot:WaitForChild("Remotes"))
local LLMClient = require(ServerRoot:WaitForChild("LLMClient"))
local PromptBinder = require(ServerRoot:WaitForChild("PromptBinder"))
local AnimController = require(ServerRoot:WaitForChild("AnimController"))

-- Analytics (optional - runs in background)
local AnalyticsFolder = Play3Root:FindFirstChild("Analytics")
if AnalyticsFolder then
	local Analytics = AnalyticsFolder:FindFirstChild("PLAY3_Analytics")
	if Analytics then
		require(Analytics)
	end

	local PurchaseTracker = AnalyticsFolder:FindFirstChild("PurchaseTracker")
	if PurchaseTracker then
		require(PurchaseTracker)
	end
end

local function log(...)
	if Config.debug then
		print("[PLAY3 NPC]", ...)
	end
end

----------------------------------------------------------------
-- HELPERS
----------------------------------------------------------------

local function getNPCConfig(npcName)
	for _, npc in ipairs(Config.NPCs) do
		if npc.name == npcName then
			return npc
		end
	end
	return nil
end

local function filterText(text, player)
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, player.UserId)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	return ok and result or text
end

local function pickFallback()
	local fallbacks = Config.Fallbacks or {"I see!", "Interesting!", "Go on..."}
	return fallbacks[math.random(1, #fallbacks)]
end

----------------------------------------------------------------
-- PROMPT CONTROL
----------------------------------------------------------------

local function getPrompt(npcName)
	local npcData = getNPCConfig(npcName)
	if not npcData then return nil end

	-- Parse path to get model
	local parts = string.split(npcData.path, ".")
	local current = game
	for i, part in ipairs(parts) do
		if i == 1 and part == "game" then
			-- skip
		elseif current then
			current = current:FindFirstChild(part)
		end
	end

	if not current then return nil end

	for _, desc in ipairs(current:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Name == "PLAY3_TalkPrompt" then
			return desc
		end
	end
	return nil
end

local function setPromptEnabled(npcName, enabled)
	local prompt = getPrompt(npcName)
	if prompt then
		prompt.Enabled = enabled
	end
end

----------------------------------------------------------------
-- ACTIVE DIALOGS
----------------------------------------------------------------

local activeDialogs = {} -- [Player] = npcName

----------------------------------------------------------------
-- DIALOG FLOW
----------------------------------------------------------------

local function onPromptTriggered(player, npcName)
	if activeDialogs[player] then return end
	activeDialogs[player] = npcName

	-- Disable prompt while in dialog
	setPromptEnabled(npcName, false)

	-- Get NPC config
	local npcData = getNPCConfig(npcName)
	local greeting = npcData and npcData.defaultLine or "Hello!"
	local color = npcData and npcData.color or "#FFFFFF"

	-- Wave animation when greeting
	AnimController.playWave(npcName)

	-- Face towards player
	local char = player.Character
	if char and char:FindFirstChild("HumanoidRootPart") then
		AnimController.faceTowards(npcName, char.HumanoidRootPart.Position)
	end

	-- Fire dialog begin to client
	Remotes.DialogBegin:FireClient(player, npcName, greeting, color, {})

	log("Dialog started:", player.Name, "->", npcName)
end

----------------------------------------------------------------
-- PLAYER MESSAGE HANDLING
----------------------------------------------------------------

Remotes.PlayerSaysToNPC.OnServerEvent:Connect(function(player, msg, _)
	local npcName = activeDialogs[player]
	if not npcName then return end
	if typeof(msg) ~= "string" then return end

	msg = msg:sub(1, 200)
	if msg == "" then return end

	log(player.Name, "says:", msg)

	-- Call LLM
	local reply = LLMClient.generate(player, npcName, msg)

	-- Fallback if LLM fails
	if not reply or reply == "" then
		reply = pickFallback()
	end

	-- Filter for Roblox compliance
	reply = filterText(reply, player)

	-- Get NPC color
	local npcData = getNPCConfig(npcName)
	local color = npcData and npcData.color or "#FFFFFF"

	-- Send to client
	Remotes.NPCBroadcast:FireClient(player, npcName, "NPC_REPLY", npcName, reply, color)

	log("NPC reply sent to", player.Name)
end)

----------------------------------------------------------------
-- DIALOG END
----------------------------------------------------------------

Remotes.DialogEnd.OnServerEvent:Connect(function(player)
	local npcName = activeDialogs[player]
	if not npcName then return end

	activeDialogs[player] = nil

	-- Re-enable prompt
	setPromptEnabled(npcName, true)

	-- Return to idle animation
	AnimController.playIdle(npcName)

	log("Dialog ended:", player.Name)
end)

----------------------------------------------------------------
-- CLEANUP
----------------------------------------------------------------

Players.PlayerRemoving:Connect(function(player)
	local npcName = activeDialogs[player]
	if npcName then
		activeDialogs[player] = nil
		setPromptEnabled(npcName, true)
		AnimController.playIdle(npcName)
	end
end)

----------------------------------------------------------------
-- INIT
----------------------------------------------------------------

PromptBinder.bindAll(onPromptTriggered)

-- Start all NPCs with idle animation
for _, npcData in ipairs(Config.NPCs) do
	AnimController.playIdle(npcData.name)
end

log("PLAY3 Chat NPC Server ready.")

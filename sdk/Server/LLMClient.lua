--[[
	PLAY3 Chat SDK - LLMClient
	Handles communication with PLAY3 AI backend
	Uses per-NPC API keys from Config.NPCs
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Play3Root = ReplicatedStorage:WaitForChild("PLAY3_MODULES")
local ServerRoot = Play3Root:WaitForChild("Server")
local Config = require(Play3Root:WaitForChild("Config"))

local LLM = {}

local function log(...)
	if Config.debug then
		print("[PLAY3 LLM]", ...)
	end
end

-- Get NPC config by name
local function getNPCConfig(npcName)
	for _, npc in ipairs(Config.NPCs) do
		if npc.name == npcName then
			return npc
		end
	end
	return nil
end

local function getNearbyPlayers(plr)
	local names = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= plr then
			table.insert(names, other.Name)
		end
	end
	if #names == 0 and plr then
		table.insert(names, plr.Name)
	end
	return names
end

function LLM.generate(plr, npcName, msg)
	local playerName = plr and plr.Name or "Player"
	local playerId = plr and tostring(plr.UserId) or "0"

	-- Get NPC config (includes API key)
	local npcData = getNPCConfig(npcName)
	if not npcData then
		warn("[PLAY3 LLM] No config found for NPC:", npcName)
		return nil
	end

	local apiKey = npcData.apiKey
	if not apiKey or apiKey == "" then
		warn("[PLAY3 LLM] No API key configured for NPC:", npcName)
		return nil
	end

	local payload = {
		action = "roleplay",
		context = {
			msg = msg or "",
			playerName = playerName,
			playerId = playerId,
			nearbyPlayers = getNearbyPlayers(plr),
			gameId = tostring(game.GameId),
			agentName = npcName,
		}
	}

	local body
	local ok, err = pcall(function()
		body = HttpService:JSONEncode(payload)
	end)
	if not ok then
		warn("[PLAY3 LLM] JSONEncode failed:", err)
		return nil
	end

	local endpoint = Config.API_URL .. "/actions"

	log("Calling", endpoint, "for", npcName)

	local success, res = pcall(HttpService.RequestAsync, HttpService, {
		Url = endpoint,
		Method = "POST",
		Headers = {
			["content-type"] = "application/json",
			["x-api-key"] = apiKey,
		},
		Body = body,
	})

	if not success then
		warn("[PLAY3 LLM] Request failed:", res)
		return nil
	end

	log("HTTP", res.StatusCode)

	if not res.Success then
		warn("[PLAY3 LLM] HTTP error:", res.StatusCode, res.StatusMessage)
		return nil
	end

	local decoded
	ok, err = pcall(function()
		decoded = HttpService:JSONDecode(res.Body)
	end)
	if not ok then
		warn("[PLAY3 LLM] JSONDecode failed:", err)
		return nil
	end

	-- Extract reply from various response formats
	local reply
	if typeof(decoded) == "string" then
		reply = decoded
	elseif typeof(decoded) == "table" then
		reply = decoded.message or decoded.dialogue or decoded.text
		if not reply and decoded.response then
			local r = decoded.response
			if typeof(r) == "string" then
				reply = r
			elseif typeof(r) == "table" then
				reply = r.message or r.dialogue or r.text
			end
		end
	end

	return reply
end

return LLM

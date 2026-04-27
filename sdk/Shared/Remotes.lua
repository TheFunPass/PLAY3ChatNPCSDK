--[[
Remotes.lua (PLAY3 / Shared)
Purpose: Ensure & expose RemoteEvents under ReplicatedStorage/PLAY3_REMOTES for both client and server.
How it works:
  - Finds "PLAY3_REMOTES" (creates if missing).
  - Ensures required RemoteEvents exist (idempotent).
Usage:
  local Remotes = require(ReplicatedStorage.PLAY3_MODULES.Shared.Remotes)
  Remotes.PlayerSaysToNPC:FireServer("hi","NPCName")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = {}

local function getOrCreateRoot()
	local root = ReplicatedStorage:FindFirstChild("PLAY3_REMOTES")
	if not root then
		root = Instance.new("Folder")
		root.Name = "PLAY3_REMOTES"
		root.Parent = ReplicatedStorage
	end
	return root
end

local ROOT = getOrCreateRoot()

local function assure(name: string)
	local r = ROOT:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = ROOT
	end
	return r
end

M.PlayerSaysToNPC = assure("PlayerSaysToNPC")
M.NPCBroadcast    = assure("NPCBroadcast")
M.DialogBegin     = assure("DialogBegin")
M.DialogEnd       = assure("DialogEnd")
M.SetSpeechText   = assure("SetSpeechText")

return M

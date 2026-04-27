--[[
AnimController.lua
Purpose: Encapsulates NPC animation state (idle/wave/cheer/walk/emotes) and facing.
How it works: Lazily loads tracks per NPC and exposes:
  - playIdle / playWave / playCheer / playWalk
  - playPoint / playLaugh / playDance (timed emotes)
  - faceTowards
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Play3Root = ReplicatedStorage:WaitForChild("PLAY3_MODULES")
local Config = require(Play3Root:WaitForChild("Config"))

local Anim = {}

-- Helper to get NPC model from Config.NPCs path
local function getModelFromConfig(npcName)
	for _, npcData in ipairs(Config.NPCs) do
		if npcData.name == npcName then
			local parts = string.split(npcData.path, ".")
			local current = game
			for i, part in ipairs(parts) do
				if i == 1 and part == "game" then
					-- skip
				elseif current then
					current = current:FindFirstChild(part)
				end
			end
			if current and current:IsA("Model") then
				local anchor = current.PrimaryPart or current:FindFirstChild("HumanoidRootPart") or current:FindFirstChildWhichIsA("BasePart")
				return current, anchor
			end
			return nil, nil
		end
	end
	return nil, nil
end

local defs = {
	idle = {
		{id = "http://www.roblox.com/asset/?id=507766666", w = 1},
		{id = "http://www.roblox.com/asset/?id=507766951", w = 1},
		{id = "http://www.roblox.com/asset/?id=507766388", w = 9},
	},
	wave = {
		{id = "http://www.roblox.com/asset/?id=507770239", w = 10},
	},
	cheer = {
		{id = "http://www.roblox.com/asset/?id=507770677", w = 10},
	},
	walk = {
		{id = "http://www.roblox.com/asset/?id=507777826", w = 10}, -- walking animation
	},

	-- Extra emote packs for mini behaviors
	point = {
		{id = "http://www.roblox.com/asset/?id=507770453", w = 10},
	},
	laugh = {
		{id = "http://www.roblox.com/asset/?id=507770818", w = 10},
	},
	-- All dances into one "dance" pool
	dance = {
		{id = "http://www.roblox.com/asset/?id=507771019", w = 10},
		{id = "http://www.roblox.com/asset/?id=507771955", w = 10},
		{id = "http://www.roblox.com/asset/?id=507772104", w = 10},
		{id = "http://www.roblox.com/asset/?id=507776043", w = 10},
		{id = "http://www.roblox.com/asset/?id=507776720", w = 10},
		{id = "http://www.roblox.com/asset/?id=507776879", w = 10},
		{id = "http://www.roblox.com/asset/?id=507777268", w = 10},
		{id = "http://www.roblox.com/asset/?id=507777451", w = 10},
		{id = "http://www.roblox.com/asset/?id=507777623", w = 10},
	},
}

local state = {} -- npcName -> { model, hum, hrp, pack, state, current }

local function loadPack(animator: Animator)
	local function load(list)
		local L = {}
		for _, it in ipairs(list) do
			local a = Instance.new("Animation")
			a.AnimationId = it.id
			local t = animator:LoadAnimation(a)
			table.insert(L, { track = t, w = it.w })
		end
		return L
	end

	local function maybeLoad(key: string)
		local defList = defs[key]
		if not defList then
			return nil
		end
		return load(defList)
	end

	return {
		idle  = maybeLoad("idle"),
		wave  = maybeLoad("wave"),
		cheer = maybeLoad("cheer"),
		walk  = maybeLoad("walk"),

		point = maybeLoad("point"),
		laugh = maybeLoad("laugh"),
		dance = maybeLoad("dance"),
	}
end

local function ensure(npcName: string)
	local rec = state[npcName]
	if rec and rec.model and rec.model.Parent then
		return rec
	end

	local model, anchor = getModelFromConfig(npcName)
	if not model then return nil end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then return nil end

	local hrp = model:FindFirstChild("HumanoidRootPart") or anchor
	if not hrp then return nil end

	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)

	rec = {
		model   = model,
		hum     = hum,
		hrp     = hrp,
		pack    = loadPack(animator),
		state   = "Idle",
		current = nil,
	}
	state[npcName] = rec
	return rec
end

local function pick(list)
	if not list or #list == 0 then
		return nil
	end

	local tot = 0
	for _, i in ipairs(list) do
		tot += i.w
	end

	local r = math.random() * tot
	local acc = 0
	for _, i in ipairs(list) do
		acc += i.w
		if r <= acc then
			return i.track
		end
	end
	return list[#list].track
end

local function stop(rec)
	if rec.current and rec.current.IsPlaying then
		rec.current:Stop(0.2)
	end
	rec.current = nil
end

function Anim.playIdle(npc: string)
	local rec = ensure(npc)
	if not rec then return end

	stop(rec)
	local t = pick(rec.pack.idle)
	if not t then return end

	t.Looped = true
	t.Priority = Enum.AnimationPriority.Core
	t:Play(0.2, 1, 1)

	rec.current = t
	rec.state = "Idle"
end

function Anim.playWave(npc: string)
	local rec = ensure(npc)
	if not rec then return end

	stop(rec)
	local t = pick(rec.pack.wave)
	if not t then return end

	t.Looped = false
	t.Priority = Enum.AnimationPriority.Action
	t:Play(0.1, 1, 1)

	rec.current = t
	rec.state = "Wave"

	-- Return to idle after wave finishes
	t.Stopped:Once(function()
		if rec.state == "Wave" then
			Anim.playIdle(npc)
		end
	end)
end

function Anim.playCheer(npc: string, seconds: number)
	local rec = ensure(npc)
	if not rec then return end

	stop(rec)
	local t = pick(rec.pack.cheer)
	if not t then return end

	t.Looped = true
	t.Priority = Enum.AnimationPriority.Action
	t:Play(0.1, 1, 1)

	rec.current = t
	rec.state = "Cheer"

	task.delay(seconds, function()
		if rec.state == "Cheer" and rec.current == t then
			Anim.playIdle(npc)
		end
	end)
end

function Anim.playWalk(npc: string)
	local rec = ensure(npc)
	if not rec then return end

	stop(rec)
	local t = pick(rec.pack.walk)
	if not t then return end

	t.Looped = true
	t.Priority = Enum.AnimationPriority.Movement
	t:Play(0.15, 1, 1)

	rec.current = t
	rec.state = "Walk"
end

-- Generic timed emote helper for mini behaviors
local function playTimedEmote(npc: string, packKey: string, seconds: number, priority: Enum.AnimationPriority)
	local rec = ensure(npc)
	if not rec then return end

	-- Only fire ambient emotes from Idle so we don't stomp waves/cheers/walk
	if rec.state ~= "Idle" then
		return
	end

	local list = rec.pack[packKey]
	if not list or #list == 0 then
		return
	end

	stop(rec)

	local t = pick(list)
	if not t then return end

	t.Looped = true
	t.Priority = priority or Enum.AnimationPriority.Action
	t:Play(0.1, 1, 1)

	rec.current = t
	rec.state = packKey

	task.delay(seconds, function()
		if rec.state == packKey and rec.current == t then
			Anim.playIdle(npc)
		end
	end)
end

function Anim.playPoint(npc: string, seconds: number)
	playTimedEmote(npc, "point", seconds or 1.5, Enum.AnimationPriority.Action)
end

function Anim.playLaugh(npc: string, seconds: number)
	playTimedEmote(npc, "laugh", seconds or 1.5, Enum.AnimationPriority.Action)
end

function Anim.playDance(npc: string, seconds: number)
	playTimedEmote(npc, "dance", seconds or 2.0, Enum.AnimationPriority.Action)
end

function Anim.faceTowards(npc: string, pos: Vector3)
	local rec = ensure(npc)
	if not rec or not rec.hrp then return end

	local lookAt = Vector3.new(pos.X, rec.hrp.Position.Y, pos.Z)
	rec.hrp.CFrame = CFrame.lookAt(rec.hrp.Position, lookAt)
end

function Anim.ensure(n)
	return ensure(n)
end

return Anim

--[[
    PLAY3 NPC Chat Client
    Supports built-in UI or custom UI via Config.UI.custom
    Hybrid text handling: scale down first, then paginate if needed
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")

local lp = Players.LocalPlayer
local playerGui = lp:WaitForChild("PlayerGui")

-- PLAY3 Modules
local Play3Root = ReplicatedStorage:WaitForChild("PLAY3_MODULES")
local SharedRoot = Play3Root:WaitForChild("Shared")
local ServerRoot = Play3Root:WaitForChild("Server")

local Remotes = require(SharedRoot:WaitForChild("Remotes"))
local Config = require(Play3Root:WaitForChild("Config"))

----------------------------------------------------------------
-- UI REFERENCES
----------------------------------------------------------------

local screenGui = nil
local container = nil
local dialogueText = nil
local speakerName = nil
local accent = nil
local inputFrame = nil
local inputBox = nil
local sendBtn = nil
local closeBtn = nil
local continueIndicator = nil

local usingCustomUI = false

----------------------------------------------------------------
-- STATE
----------------------------------------------------------------

local inDialog = false
local currentNPC = nil
local isTyping = false
local currentFullText = ""
local typewriteThread = nil

-- Pagination state
local textPages = {}
local currentPage = 0
local waitingForContinue = false
local autoAdvanceThread = nil
local AUTO_ADVANCE_DELAY = 2 -- seconds

-- Text size settings
local MAX_TEXT_SIZE = 22
local MIN_TEXT_SIZE = 14

----------------------------------------------------------------
-- HELPER: Get instance from path
----------------------------------------------------------------

local function getInstanceFromPath(pathStr, root)
    if not pathStr then return nil end

    local parts = string.split(pathStr, ".")
    local current = root or game

    for i, part in ipairs(parts) do
        if i == 1 and part == "game" then
            current = game
        elseif current then
            current = current:FindFirstChild(part)
        end
    end

    return current
end

----------------------------------------------------------------
-- FIND CUSTOM UI
----------------------------------------------------------------

local function findCustomUI()
    local customConfig = Config.UI and Config.UI.custom
    if not customConfig then return false end

    screenGui = getInstanceFromPath(customConfig.screenGui)
    if not screenGui then
        local guiName = customConfig.screenGui:match("[^.]+$")
        screenGui = playerGui:WaitForChild(guiName, 5)
    end

    if not screenGui then
        warn("[PLAY3] Custom UI not found:", customConfig.screenGui)
        return false
    end

    container = screenGui:FindFirstChild(customConfig.container, true)
    speakerName = screenGui:FindFirstChild(customConfig.speakerName, true)
    dialogueText = screenGui:FindFirstChild(customConfig.dialogueText, true)
    inputBox = screenGui:FindFirstChild(customConfig.inputBox, true)

    if customConfig.sendButton then
        sendBtn = screenGui:FindFirstChild(customConfig.sendButton, true)
    end
    if customConfig.closeButton then
        closeBtn = screenGui:FindFirstChild(customConfig.closeButton, true)
    end

    if not container or not dialogueText then
        warn("[PLAY3] Custom UI missing required elements (container, dialogueText)")
        return false
    end

    print("[PLAY3] Using custom UI:", customConfig.screenGui)
    return true
end

----------------------------------------------------------------
-- CREATE BUILT-IN UI
----------------------------------------------------------------

local function createBuiltInUI()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "PLAY3DialogueUI"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui

    container = Instance.new("Frame")
    container.Name = "Container"
    container.Position = UDim2.new(0.175, 0, 0.92, 0)
    container.Size = UDim2.new(0.647, 0, 0.197, 0)
    container.AnchorPoint = Vector2.new(0, 1)
    container.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
    container.BackgroundTransparency = 0.15
    container.BorderSizePixel = 0
    container.Visible = false
    container.Parent = screenGui

    local containerCorner = Instance.new("UICorner")
    containerCorner.CornerRadius = UDim.new(0, 8)
    containerCorner.Parent = container

    closeBtn = Instance.new("TextButton")
    closeBtn.Name = "CloseBtn"
    closeBtn.Position = UDim2.new(0.955, 0, 0.08, 0)
    closeBtn.Size = UDim2.new(0.035, 0, 0.22, 0)
    closeBtn.BackgroundColor3 = Color3.fromRGB(180, 60, 60)
    closeBtn.BorderSizePixel = 0
    closeBtn.Text = "X"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.FredokaOne
    closeBtn.TextScaled = true
    closeBtn.Parent = container

    local closeBtnCorner = Instance.new("UICorner")
    closeBtnCorner.CornerRadius = UDim.new(0, 4)
    closeBtnCorner.Parent = closeBtn

    accent = Instance.new("Frame")
    accent.Name = "Accent"
    accent.Position = UDim2.new(0.015, 0, 0.075, 0)
    accent.Size = UDim2.new(0.008, 0, 0.85, 0)
    accent.BackgroundColor3 = Color3.fromRGB(255, 150, 180)
    accent.BorderSizePixel = 0
    accent.Parent = container

    local accentCorner = Instance.new("UICorner")
    accentCorner.CornerRadius = UDim.new(1, 0)
    accentCorner.Parent = accent

    speakerName = Instance.new("TextLabel")
    speakerName.Name = "SpeakerName"
    speakerName.Position = UDim2.new(0.035, 0, 0.08, 0)
    speakerName.Size = UDim2.new(0.18, 0, 0.22, 0)
    speakerName.BackgroundColor3 = Color3.fromRGB(255, 150, 180)
    speakerName.BackgroundTransparency = 0
    speakerName.BorderSizePixel = 0
    speakerName.Text = "NPC"
    speakerName.TextColor3 = Color3.fromRGB(255, 255, 255)
    speakerName.Font = Enum.Font.FredokaOne
    speakerName.TextScaled = true
    speakerName.Parent = container

    local nameCorner = Instance.new("UICorner")
    nameCorner.CornerRadius = UDim.new(0, 4)
    nameCorner.Parent = speakerName

    local nameStroke = Instance.new("UIStroke")
    nameStroke.Color = Color3.fromRGB(0, 0, 0)
    nameStroke.Parent = speakerName

    local nameConstraint = Instance.new("UITextSizeConstraint")
    nameConstraint.MaxTextSize = 24
    nameConstraint.MinTextSize = 8
    nameConstraint.Parent = speakerName

    dialogueText = Instance.new("TextLabel")
    dialogueText.Name = "DialogueText"
    dialogueText.Position = UDim2.new(0.035, 0, 0.34, 0)
    dialogueText.Size = UDim2.new(0.93, 0, 0.58, 0)
    dialogueText.BackgroundTransparency = 1
    dialogueText.BorderSizePixel = 0
    dialogueText.Text = ""
    dialogueText.TextColor3 = Color3.fromRGB(255, 255, 255)
    dialogueText.Font = Enum.Font.FredokaOne
    dialogueText.TextSize = MAX_TEXT_SIZE
    dialogueText.TextXAlignment = Enum.TextXAlignment.Left
    dialogueText.TextYAlignment = Enum.TextYAlignment.Top
    dialogueText.TextWrapped = true
    dialogueText.Parent = container

    local textStroke = Instance.new("UIStroke")
    textStroke.Color = Color3.fromRGB(0, 0, 0)
    textStroke.Parent = dialogueText

    -- Continue indicator (three dots)
    continueIndicator = Instance.new("TextLabel")
    continueIndicator.Name = "ContinueIndicator"
    continueIndicator.Position = UDim2.new(0.92, 0, 0.82, 0)
    continueIndicator.Size = UDim2.new(0.06, 0, 0.15, 0)
    continueIndicator.BackgroundTransparency = 1
    continueIndicator.Text = "..."
    continueIndicator.TextColor3 = Color3.fromRGB(255, 255, 255)
    continueIndicator.Font = Enum.Font.FredokaOne
    continueIndicator.TextScaled = true
    continueIndicator.Visible = false
    continueIndicator.Parent = container

    local indicatorStroke = Instance.new("UIStroke")
    indicatorStroke.Color = Color3.fromRGB(0, 0, 0)
    indicatorStroke.Parent = continueIndicator

    -- Animate the indicator (pulsing opacity)
    task.spawn(function()
        while true do
            if continueIndicator and continueIndicator.Visible then
                TweenService:Create(continueIndicator, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                    TextTransparency = 0.5
                }):Play()
                task.wait(0.4)
                TweenService:Create(continueIndicator, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                    TextTransparency = 0
                }):Play()
                task.wait(0.4)
            else
                task.wait(0.1)
            end
        end
    end)

    inputFrame = Instance.new("Frame")
    inputFrame.Name = "InputFrame"
    inputFrame.Position = UDim2.new(0.175, 0, 0.935, 0)
    inputFrame.Size = UDim2.new(0.647, 0, 0.055, 0)
    inputFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
    inputFrame.BackgroundTransparency = 0.15
    inputFrame.BorderSizePixel = 0
    inputFrame.Visible = false
    inputFrame.Parent = screenGui

    local inputCorner = Instance.new("UICorner")
    inputCorner.CornerRadius = UDim.new(0, 8)
    inputCorner.Parent = inputFrame

    inputBox = Instance.new("TextBox")
    inputBox.Name = "InputBox"
    inputBox.Position = UDim2.new(0.02, 0, 0.15, 0)
    inputBox.Size = UDim2.new(0.78, 0, 0.7, 0)
    inputBox.BackgroundTransparency = 1
    inputBox.Text = ""
    inputBox.PlaceholderText = "Type your message..."
    inputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
    inputBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
    inputBox.Font = Enum.Font.FredokaOne
    inputBox.TextSize = 16
    inputBox.TextXAlignment = Enum.TextXAlignment.Left
    inputBox.ClearTextOnFocus = false
    inputBox.Parent = inputFrame

    sendBtn = Instance.new("TextButton")
    sendBtn.Name = "SendBtn"
    sendBtn.Position = UDim2.new(0.82, 0, 0.15, 0)
    sendBtn.Size = UDim2.new(0.16, 0, 0.7, 0)
    sendBtn.BackgroundColor3 = Color3.fromRGB(255, 150, 180)
    sendBtn.BorderSizePixel = 0
    sendBtn.Text = "Send"
    sendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    sendBtn.Font = Enum.Font.FredokaOne
    sendBtn.TextScaled = true
    sendBtn.Parent = inputFrame

    local sendCorner = Instance.new("UICorner")
    sendCorner.CornerRadius = UDim.new(0, 4)
    sendCorner.Parent = sendBtn

    local sendConstraint = Instance.new("UITextSizeConstraint")
    sendConstraint.MaxTextSize = 14
    sendConstraint.Parent = sendBtn

    print("[PLAY3] Using built-in UI")
end

----------------------------------------------------------------
-- UI SHOW/HIDE
----------------------------------------------------------------

local function showUI()
    if not container then return end
    container.Visible = true

    if not usingCustomUI then
        container.BackgroundTransparency = 1
        TweenService:Create(container, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.15
        }):Play()

        if inputFrame then
            inputFrame.Visible = true
        end
    end
end

local function hideUI()
    if not container then return end

    if continueIndicator then
        continueIndicator.Visible = false
    end

    if not usingCustomUI then
        TweenService:Create(container, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            BackgroundTransparency = 1
        }):Play()

        task.delay(0.2, function()
            if not inDialog and container then
                container.Visible = false
            end
        end)

        if inputFrame then
            inputFrame.Visible = false
        end
    else
        container.Visible = false
    end
end

----------------------------------------------------------------
-- ACCENT COLOR
----------------------------------------------------------------

local function hexToColor3(hex)
    hex = hex:gsub("#", "")
    local r = tonumber(hex:sub(1, 2), 16) or 255
    local g = tonumber(hex:sub(3, 4), 16) or 150
    local b = tonumber(hex:sub(5, 6), 16) or 180
    return Color3.fromRGB(r, g, b)
end

local function setAccentColor(color)
    if not usingCustomUI then
        if accent then accent.BackgroundColor3 = color end
        if speakerName then speakerName.BackgroundColor3 = color end
        if sendBtn then sendBtn.BackgroundColor3 = color end
    end
end

----------------------------------------------------------------
-- TEXT FITTING & PAGINATION
----------------------------------------------------------------

local function getTextBounds(text, fontSize, maxWidth)
    local params = Instance.new("GetTextBoundsParams")
    params.Text = text
    params.Font = Font.fromEnum(dialogueText.Font)
    params.Size = fontSize
    params.Width = maxWidth

    local success, bounds = pcall(function()
        return TextService:GetTextBoundsAsync(params)
    end)

    if success then
        return bounds
    else
        -- Fallback estimate
        return Vector2.new(#text * fontSize * 0.5, fontSize * math.ceil(#text * fontSize * 0.5 / maxWidth))
    end
end

local function doesTextFit(text, fontSize)
    if not dialogueText then return true end

    local maxWidth = dialogueText.AbsoluteSize.X
    local maxHeight = dialogueText.AbsoluteSize.Y

    local bounds = getTextBounds(text, fontSize, maxWidth)
    return bounds.Y <= maxHeight
end

local function findBestFontSize(text)
    -- Try from max to min size
    for size = MAX_TEXT_SIZE, MIN_TEXT_SIZE, -1 do
        if doesTextFit(text, size) then
            return size, true -- size, fits
        end
    end
    return MIN_TEXT_SIZE, false -- min size, doesn't fit
end

local function splitIntoPages(text)
    local pages = {}
    local words = string.split(text, " ")
    local currentPage = ""
    local maxWidth = dialogueText.AbsoluteSize.X

    for _, word in ipairs(words) do
        local testText = currentPage == "" and word or (currentPage .. " " .. word)

        if doesTextFit(testText, MIN_TEXT_SIZE) then
            currentPage = testText
        else
            if currentPage ~= "" then
                table.insert(pages, currentPage)
            end
            currentPage = word
        end
    end

    if currentPage ~= "" then
        table.insert(pages, currentPage)
    end

    return pages
end

----------------------------------------------------------------
-- TYPEWRITER WITH PAGINATION
----------------------------------------------------------------

-- Forward declarations for functions that reference each other
local skipToEnd
local startAutoAdvanceTimer
local advancePage
local typePageContent

skipToEnd = function()
    if waitingForContinue then
        return false -- Don't skip if waiting for page continue
    end

    if not isTyping then return false end

    if typewriteThread then
        task.cancel(typewriteThread)
        typewriteThread = nil
    end

    -- Show current page fully
    if dialogueText and currentFullText ~= "" then
        dialogueText.Text = currentFullText
    end

    isTyping = false

    -- If there are more pages, show continue indicator and start auto-advance
    if currentPage < #textPages then
        waitingForContinue = true
        if continueIndicator then
            continueIndicator.Visible = true
        end
        startAutoAdvanceTimer()
    else
        -- Final page - show input
        if not usingCustomUI and inputFrame then
            inputFrame.Visible = true
        end
    end

    return true
end

startAutoAdvanceTimer = function()
    -- Cancel any existing timer
    if autoAdvanceThread then
        task.cancel(autoAdvanceThread)
        autoAdvanceThread = nil
    end

    autoAdvanceThread = task.delay(AUTO_ADVANCE_DELAY, function()
        -- Clear reference BEFORE calling advancePage to avoid self-cancel error
        autoAdvanceThread = nil
        if waitingForContinue then
            advancePage()
        end
    end)
end

advancePage = function()
    if not waitingForContinue then return false end

    -- Cancel auto-advance timer
    if autoAdvanceThread then
        task.cancel(autoAdvanceThread)
        autoAdvanceThread = nil
    end

    waitingForContinue = false
    if continueIndicator then
        continueIndicator.Visible = false
    end

    currentPage = currentPage + 1
    if currentPage <= #textPages then
        typePageContent(textPages[currentPage])
    end

    return true
end

typePageContent = function(text, onComplete)
    if not dialogueText then
        if onComplete then onComplete() end
        return
    end

    dialogueText.Text = ""
    currentFullText = text
    isTyping = true

    local speed = (Config.UI and Config.UI.typewriterSpeed) or 0.025

    typewriteThread = task.spawn(function()
        for i = 1, #text do
            if not isTyping then return end

            dialogueText.Text = string.sub(text, 1, i)

            local char = string.sub(text, i, i)
            local nextChar = string.sub(text, i + 1, i + 1)

            local delay = speed + (math.random() - 0.5) * 0.015

            if char == "." or char == "!" or char == "?" then
                if nextChar ~= "" and nextChar ~= "." then
                    delay = delay + 0.25 + math.random() * 0.15
                end
            elseif char == "," then
                delay = delay + 0.1 + math.random() * 0.08
            elseif char == "~" then
                delay = delay + 0.08
            elseif char == "-" then
                delay = delay + 0.05
            end

            task.wait(delay)
        end

        isTyping = false
        typewriteThread = nil

        -- Check if more pages
        if currentPage < #textPages then
            waitingForContinue = true
            if continueIndicator then
                continueIndicator.Visible = true
            end
            startAutoAdvanceTimer()
        else
            -- Final page done - show input
            if not usingCustomUI and inputFrame then
                inputFrame.Visible = true
            end
        end

        if onComplete then onComplete() end
    end)
end

local function typeText(text, onComplete)
    if not dialogueText then
        if onComplete then onComplete() end
        return
    end

    if typewriteThread then
        task.cancel(typewriteThread)
        typewriteThread = nil
    end

    showUI()

    -- Reset pagination state
    textPages = {}
    currentPage = 1
    waitingForContinue = false
    if continueIndicator then
        continueIndicator.Visible = false
    end

    -- Wait a frame for AbsoluteSize to be valid
    task.wait()

    -- Find best font size
    local bestSize, fits = findBestFontSize(text)
    dialogueText.TextSize = bestSize

    if fits then
        -- Text fits at this size, just type it
        textPages = {text}
        typePageContent(text, onComplete)
    else
        -- Text doesn't fit even at min size, paginate
        textPages = splitIntoPages(text)

        -- Hide input during pagination (will show on final page)
        if not usingCustomUI and inputFrame and #textPages > 1 then
            inputFrame.Visible = false
        end

        typePageContent(textPages[1], onComplete)
    end
end

----------------------------------------------------------------
-- FUNCTIONS
----------------------------------------------------------------

local function sendMessage()
    if not inputBox then return end
    local text = inputBox.Text
    if text == "" then return end
    if not inDialog then return end

    inputBox.Text = ""
    Remotes.PlayerSaysToNPC:FireServer(text, currentNPC)
end

local function openDialog(npcName, greeting, color)
    currentNPC = npcName
    inDialog = true

    if color and color ~= "" then
        setAccentColor(hexToColor3(color))
    end

    if speakerName then
        speakerName.Text = npcName
    end

    if greeting and greeting ~= "" then
        typeText(greeting)
    end

    task.wait(0.3)
    if inputBox then
        inputBox:CaptureFocus()
    end
end

local function closeDialog()
    if not inDialog then return end

    inDialog = false
    currentNPC = nil

    if typewriteThread then
        task.cancel(typewriteThread)
        typewriteThread = nil
    end
    isTyping = false
    waitingForContinue = false
    textPages = {}
    currentPage = 0

    hideUI()
    Remotes.DialogEnd:FireServer()
end

----------------------------------------------------------------
-- EVENTS
----------------------------------------------------------------

Remotes.DialogBegin.OnClientEvent:Connect(function(npcName, greeting, color, ...)
    openDialog(npcName, greeting, color)
end)

Remotes.NPCBroadcast.OnClientEvent:Connect(function(npcName, msgType, speaker, text, color)
    if inDialog and npcName == currentNPC then
        typeText(text)
    end
end)

-- Tap to skip or advance page
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end

    if input.UserInputType == Enum.UserInputType.MouseButton1 or
       input.UserInputType == Enum.UserInputType.Touch then
        if waitingForContinue then
            advancePage()
        elseif isTyping then
            skipToEnd()
        end
    end

    if input.KeyCode == Enum.KeyCode.Escape and inDialog then
        closeDialog()
    end
end)

----------------------------------------------------------------
-- INIT
----------------------------------------------------------------

usingCustomUI = findCustomUI()
if not usingCustomUI then
    createBuiltInUI()
end

if sendBtn then
    sendBtn.MouseButton1Click:Connect(sendMessage)
end

if closeBtn then
    closeBtn.MouseButton1Click:Connect(closeDialog)
end

if inputBox then
    inputBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            sendMessage()
            if inDialog then
                task.wait(0.05)
                inputBox:CaptureFocus()
            end
        end
    end)
end

----------------------------------------------------------------
-- NPC LOOK-AT (Client-side, no lag)
----------------------------------------------------------------

local LOOK_AT_DISTANCE = 15
local LOOK_AT_SPEED = 0.1
local DIALOG_CLOSE_DISTANCE = 20

-- Cache NPC models and their root parts
local npcCache = {}

local function cacheNPCModels()
    for _, npcData in ipairs(Config.NPCs) do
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
            local hrp = current:FindFirstChild("HumanoidRootPart")
            if hrp then
                npcCache[npcData.name] = {
                    model = current,
                    hrp = hrp,
                    originalCFrame = hrp.CFrame
                }
            end
        end
    end
end

-- Smooth look-at on client + auto-close dialog if too far
RunService.Heartbeat:Connect(function()
    local char = lp.Character
    if not char then return end
    local playerHRP = char:FindFirstChild("HumanoidRootPart")
    if not playerHRP then return end

    local playerPos = playerHRP.Position

    for npcName, data in pairs(npcCache) do
        if data.hrp and data.hrp.Parent then
            local npcPos = data.hrp.Position
            local distance = (playerPos - npcPos).Magnitude

            -- Auto-close dialog if player walks too far
            if inDialog and currentNPC == npcName and distance > DIALOG_CLOSE_DISTANCE then
                closeDialog()
            end

            if distance <= LOOK_AT_DISTANCE then
                -- Face towards player (Y-axis only)
                local lookAt = Vector3.new(playerPos.X, npcPos.Y, playerPos.Z)
                local targetCFrame = CFrame.lookAt(npcPos, lookAt)

                -- Smooth interpolation
                data.hrp.CFrame = data.hrp.CFrame:Lerp(targetCFrame, LOOK_AT_SPEED)
            end
        end
    end
end)

-- Cache models after a short delay (wait for workspace to load)
task.delay(1, cacheNPCModels)

print("[PLAY3] Chat Client ready.")

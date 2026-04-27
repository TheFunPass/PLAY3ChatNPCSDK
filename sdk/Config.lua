--[[
	PLAY3 Chat NPC SDK Configuration

	SETUP:
	1. Define your NPCs in the NPCs table below
	2. For each NPC, provide:
	   - name: Display name shown in dialogue
	   - path: Full path to the NPC model (e.g. "game.Workspace.NPCs.Shopkeeper")
	   - apiKey: Your PLAY3 API key for this NPC (get one at https://play3.ai)
	   - color: Hex color for accent (optional, defaults to "#FFFFFF")
	   - defaultLine: Greeting message (optional)

	3. UI Options:
	   - Use built-in UI: Just leave UI.custom = nil
	   - Use YOUR UI: Set UI.custom with paths to your elements
]]

return {
	API_URL = "https://play3-ai-assistant-605640375727.us-central1.run.app",

	-- Define your NPCs here
	NPCs = {
		{
			name = "Guide",                              -- Display name in dialogue
			path = "game.Workspace.NPCs.Guide",          -- Path to NPC model
			apiKey = "YOUR_API_KEY_HERE",                -- Get from https://play3.ai
			color = "#5A7FFF",                           -- Accent color (hex)
			defaultLine = "Hey there! How can I help?", -- Greeting message
		},
		-- Add more NPCs:
		-- {
		-- 	name = "Shopkeeper",
		-- 	path = "game.Workspace.NPCs.Shopkeeper",
		-- 	apiKey = "YOUR_API_KEY_HERE",
		-- 	color = "#FF9933",
		-- 	defaultLine = "Welcome to my shop!",
		-- },
	},

	-- Proximity Prompt settings
	Prompt = {
		Action = "Talk",
		Object = "",
		Hold = 0,
		Distance = 8,
		LOS = false,
	},

	-- UI Configuration
	UI = {
		--[[
		    OPTION 1: Built-in UI (default)
		    Just leave custom = nil and the SDK creates the dialogue UI for you.

		    OPTION 2: Use YOUR own UI
		    Set custom to point to your existing UI elements:

		    custom = {
		        screenGui = "game.StarterGui.MyDialogueUI",  -- Your ScreenGui name
		        container = "Container",                      -- Frame that shows/hides
		        speakerName = "NameLabel",                   -- TextLabel for NPC name
		        dialogueText = "DialogueText",               -- TextLabel for dialogue
		        inputBox = "InputBox",                       -- TextBox for player typing
		        sendButton = "SendBtn",                      -- TextButton to send (optional)
		        closeButton = "CloseBtn",                    -- TextButton to close (optional)
		    },
		]]
		custom = nil,  -- Set to table above to use your own UI

		-- Typewriter effect speed (seconds per character)
		typewriterSpeed = 0.025,
	},

	-- Fallback responses when AI is unavailable
	Fallbacks = {
		"Hmm, what was that?",
		"Interesting! Tell me more.",
		"Got it! What else?",
	},

	debug = false,  -- Set to true for console logging
}

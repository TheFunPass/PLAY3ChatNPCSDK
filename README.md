# PLAY3 Chat NPC SDK

AI-powered NPC conversations for Roblox games.

## Installation

### Option 1: Rojo (Recommended)

Use the included `default.project.json`:

```bash
rojo build -o PLAY3ChatNPC.rbxm
```

Then insert the `.rbxm` file into your game.

### Option 2: Manual Installation

Place files in your Roblox hierarchy as follows:

```
ReplicatedStorage/
└── PLAY3_MODULES/
    ├── Config              (ModuleScript) ← sdk/Config.lua
    ├── Analytics/          (Folder)
    │   ├── HashLib/
    │   │   ├── init        (ModuleScript) ← sdk/Analytics/HashLib/init.lua
    │   │   └── Base64      (ModuleScript) ← sdk/Analytics/HashLib/Base64.lua
    │   ├── PLAY3_Analytics (ModuleScript) ← sdk/Analytics/PLAY3_Analytics.lua
    │   ├── Profileanalyzer (ModuleScript) ← sdk/Analytics/Profileanalyzer.lua
    │   └── PurchaseTracker (ModuleScript) ← sdk/Analytics/PurchaseTracker.lua
    ├── Server/             (Folder)
    │   ├── AnimController  (ModuleScript) ← sdk/Server/AnimController.lua
    │   ├── LLMClient       (ModuleScript) ← sdk/Server/LLMClient.lua
    │   └── PromptBinder    (ModuleScript) ← sdk/Server/PromptBinder.lua
    └── Shared/             (Folder)
        └── Remotes         (ModuleScript) ← sdk/Shared/Remotes.lua

ServerScriptService/
└── PLAY3_SERVER/
    └── Main                (Script) ← sdk/Server/Main.server.lua

StarterPlayer/
└── StarterPlayerScripts/
    └── PLAY3Client/
        └── NPCChatClient   (LocalScript) ← sdk/Client/NPCChatClient.client.lua
```

## Configuration

Edit `Config.lua` to add your NPCs:

```lua
NPCs = {
    {
        name = "Guide",                          -- Display name
        path = "game.Workspace.NPCs.Guide",      -- Path to NPC model
        apiKey = "YOUR_API_KEY",                 -- From https://play3.ai
        color = "#5A7FFF",                       -- Accent color (hex)
        defaultLine = "Hey! How can I help?",   -- Greeting
    },
},
```

## Features

- AI-powered conversations via PLAY3 backend
- Per-NPC API keys and configuration
- Built-in dialogue UI with typewriter effect
- Custom UI support (point to your own UI elements)
- Text pagination for long messages
- Auto-close dialogue when player walks away
- Client-side NPC look-at (no server lag)
- NPC animations (wave greeting, idle)
- Session analytics
- Purchase tracking (reports natural in-game purchases)

## Custom UI

To use your own dialogue UI instead of the built-in one:

```lua
UI = {
    custom = {
        screenGui = "game.StarterGui.MyDialogueUI",
        container = "Container",
        speakerName = "NameLabel",
        dialogueText = "DialogueText",
        inputBox = "InputBox",
        sendButton = "SendBtn",      -- optional
        closeButton = "CloseBtn",    -- optional
    },
},
```

## License

MIT

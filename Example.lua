local Link = "https://raw.githubusercontent.com/girlmagnet123/sutz-ui-library/main/"

local Library = loadstring(game:HttpGet(Link .. "SutzUI.lua"))()
local ThemeManager = loadstring(game:HttpGet(Link .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(Link .. "addons/SaveManager.lua"))()

local Toggles = Library.Toggles
local Options = Library.Options

local Window = Library:CreateWindow({
	Title = "Sutz UI",
	Subtitle = "Example",
	Version = "v" .. Library.Version,
	ToggleKey = Enum.KeyCode.RightShift,
})

Window:AddTab("Player")
local Visuals = Window:AddTab("Visuals")
Window:AddTab("World")
Window:AddTab("Miscellaneous")
local Settings = Window:AddTab("Settings")

local InfoBox = Visuals:AddLeftTabbox()
local Info = InfoBox:AddTab("Player Info")
local InfoSettings = InfoBox:AddTab("Settings")

Info:AddToggle("Nametags", { Text = "Nametags", Default = true, Tooltip = "Show names above players" })
	:AddColorPicker("NametagColor", { Default = Color3.fromHex("ffffff"), Title = "Nametag color" })
Info:AddToggle("Distance", { Text = "Display Distance", Default = true })
Info:AddToggle("Healthbars", { Text = "Healthbars", Default = true })
	:AddColorPicker("HealthbarColor", { Default = Color3.fromHex("7fd6a0") })
Info:AddToggle("QuestArrows", { Text = "Quest Arrows", Default = true })
	:AddKeyPicker("QuestArrowKey", { Default = "Q", SyncToggle = true })
Info:AddDivider()
Info:AddLabel("Long text wraps by itself, so you can write notes in here.", true)
InfoSettings:AddSlider("NametagSize", { Text = "Nametag Size", Min = 8, Max = 32, Default = 14, Suffix = "px" })

local Local = Visuals:AddLeftGroupbox("Local")
Local:AddToggle("Trail", { Text = "Ghost Trail", Default = true }):AddColorPicker("TrailColor", { Default = Color3.fromHex("e35fc0") })
Local:AddSlider("TrailTransparency", { Text = "Trail Transparency", Default = 33, Suffix = "%", ShowIf = "Trail" })
Local:AddToggle("CustomCharacter", { Text = "Use Custom Character" })
Local:AddDropdown("Character", { Text = "Selected Character", Values = { "Bandit Boss", "Knight", "Wizard" }, Default = 1 })
Local:AddDropdown("Parts", { Text = "Visible Parts", Values = { "Head", "Torso", "Arms", "Legs" }, Default = { "Head", "Torso" }, Multi = true })
Local:AddInput("Nickname", { Text = "Nickname", Placeholder = "Type a name...", MaxLength = 20, Finished = true })

local Crosshair = Visuals:AddRightGroupbox("Crosshair")
Crosshair:AddToggle("Crosshair", { Text = "Enable Crosshair", Default = true }):AddColorPicker("CrosshairColor", { Default = Color3.fromHex("ff5a8a") })
Crosshair:AddToggle("CenterDot", { Text = "Show Center Dot" })
Crosshair:AddSlider("CrosshairSize", { Text = "Crosshair Size", Default = 7, Suffix = "px" })
Crosshair:AddSlider("CrosshairSpacing", { Text = "Crosshair Spacing", Max = 20, Default = 2, Suffix = "px" })

local Render = Visuals:AddRightGroupbox("Render")
Render:AddSlider("Brightness", { Text = "Brightness", Default = 0, Suffix = "%" })
Render:AddSlider("Saturation", { Text = "Saturation", Default = 65, Suffix = "%" })
Render:AddToggle("Bloom", { Text = "Bloom" })
Render:AddSlider("Intensity", { Text = "Intensity", Max = 40, Default = 12 })
Render:AddLabel("Screenshot key"):AddKeyPicker("ScreenshotKey", { Default = "P", Mode = "Press" })
Render:AddButton({ Text = "Apply", Primary = true, Callback = function()
	Library:Notify({ Title = "Applied", Text = "Your render settings are on." })
end }):AddButton("Reset", function()
	Options.Brightness:SetValue(0)
	Options.Saturation:SetValue(50)
end)

local Live = Library:CreateStatusPanel({ Title = "Live Status", Status = "Eating" })
local Now = Live:AddGroup("Right Now")
Now:AddState({ Text = "Eating", Detail = "Food 27%", Tag = "In Combat" })
local Stats = Live:AddGroup("Player Name")
local Health = Stats:AddBar("Health", { Value = 937, Max = 1541, ShowAmount = true, Color = Color3.fromHex("5fd08a") })
Stats:AddBar("Stamina", { Value = 100, Color = Color3.fromHex("58a6ff") })
Stats:AddBar("Food", { Value = 27, Color = Color3.fromHex("f2b84b") })
Stats:AddBar("Fatigue", { Value = 48, Limit = 65, Color = Color3.fromHex("b765ff") })
Stats:AddRow("Total Power", 262)
Stats:AddRow("Money", "$0")
local Run = Live:AddGroup("This Run")
local Time = Run:AddRow("Time", "0:01")
Run:AddRow("Total Points", 0)

Window:SelectTab("Visuals")

task.spawn(function()
	local seconds = 0
	while not Library.Unloaded do
		seconds += 1
		Time:Set(("%d:%02d"):format(seconds // 60, seconds % 60))
		Health:Set(math.min(937 + seconds * 10, 1541))
		task.wait(1)
	end
end)

Toggles.Crosshair:OnChanged(function(value)
	print("Crosshair is", value)
end)

Library:OnUnload(function()
	print("Menu unloaded")
end)

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
ThemeManager:SetFolder("SutzUI")
SaveManager:SetFolder("SutzUI/Example")
SaveManager:IgnoreThemeSettings()

Library:BuildMenuSection(Settings)
ThemeManager:ApplyToTab(Settings)
SaveManager:BuildConfigSection(Settings)
SaveManager:LoadAutoloadConfig()

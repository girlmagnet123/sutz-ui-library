# SutzUI

A compact dark menu library for Roblox, in one file.

```lua
local Link = "https://raw.githubusercontent.com/girlmagnet123/sutz-ui-library/main/"

local Library = loadstring(game:HttpGet(Link .. "SutzUI.lua"))()
local ThemeManager = loadstring(game:HttpGet(Link .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(Link .. "addons/SaveManager.lua"))()

local Window = Library:CreateWindow({ Title = "Sutz UI", Subtitle = "Admin Panel" })
local Tab = Window:AddTab("Visuals")
local Settings = Window:AddTab("Settings")
local Box = Tab:AddLeftGroupbox("Crosshair")

Box:AddToggle("Crosshair", { Text = "Enable Crosshair", Default = true, Callback = print })
Box:AddSlider("Size", { Text = "Crosshair Size", Min = 0, Max = 100, Default = 7, Suffix = "px" })

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
ThemeManager:SetFolder("MyScripts")
SaveManager:SetFolder("MyScripts/ThisGame")
SaveManager:IgnoreThemeSettings()

Library:BuildMenuSection(Settings)
ThemeManager:ApplyToTab(Settings)
SaveManager:BuildConfigSection(Settings)
SaveManager:LoadAutoloadConfig()
```

Keep that last block at the end of your script, after every control has been added. Both managers are optional.

In your own Roblox game, put each file in its own ModuleScript and use `require` instead of the loadstring lines. LocalScripts cannot use `loadstring`.

See `Example.lua` for every control.

| Part | How |
|---|---|
| Boxes | `AddLeftGroupbox`, `AddRightGroupbox`, `AddLeftTabbox`, `AddRightTabbox` |
| Controls | `AddToggle`, `AddSlider`, `AddDropdown`, `AddInput`, `AddButton`, `AddLabel`, `AddDivider` |
| On a toggle or label | `:AddColorPicker(id, info)`, `:AddKeyPicker(id, info)` |
| Values | `Library.Toggles.Id.Value`, `Library.Options.Id.Value`, `:SetValue(v)`, `:OnChanged(fn)` |
| Only show when | `ShowIf = "ToggleId"` or a function |
| Live panel | `Library:CreateStatusPanel(info)`, then `AddGroup`, `AddState`, `AddBar`, `AddRow` |
| Saving | `Library:GetConfig()` gives text, `Library:LoadConfig(text)` puts it back |
| Other | `Library:Notify`, `SetTheme`, `SetScale`, `Toggle`, `Unload` |

## Settings page

| Part | What it adds |
|---|---|
| `Library:BuildMenuSection(tab)` | Menu key, unload key, keybind list switch, animations, menu size, Unload button |
| `ThemeManager:ApplyToTab(tab)` | 9 built-in themes, color pickers, custom themes, a default theme |
| `SaveManager:BuildConfigSection(tab)` | Create, load, overwrite, delete and autoload configs |

- `SaveManager:SetIgnoreIndexes({ "Id" })` leaves a control out of configs.
- `Library:OnUnload(fn)` runs when the menu unloads. Stop your own loops and undo your changes there, or check `Library.Unloaded`.
- Files are saved only where `writefile` exists. Without it, configs and themes last until you leave.

## Running it again

Run your script again and the new menu unloads the old one first, so you can test changes without pressing Unload. Only one menu is open at a time.

Your own loops and changes are yours to stop, so the old run does not keep working in the background:

```lua
Library:OnUnload(function()
	-- put things back, like walk speed
end)

while not Library.Unloaded do
	task.wait(1)
end
```

## Keybind list

A small panel on the left shows each key, its mode, and which ones are on. `BuildMenuSection` adds it for you, or call `Library:CreateKeybindList()` yourself.

- Drag it by its title. Keys set to None are left out.
- `AddKeyPicker("Id", { Text = "Name in the list" })` changes its name, and `NoUI = true` hides it.
- It starts off on phones.

## Animations

![The menu moving](preview-animations.gif)

On by default, with a switch in `BuildMenuSection`. Turn them off in code with `Library:SetAnimations(false)`. They start off for players who use Roblox's reduced motion setting.

Right Shift hides the menu. On phones there is a Menu button.

The menu only draws controls. Anything that matters, like giving items, must be checked on the server.

Tests: `bash tests/test.sh`

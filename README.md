# SutzUI

A compact dark menu library for Roblox, in one file.

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/girlmagnet123/sutz-ui-library/main/SutzUI.lua"))()

local Window = Library:CreateWindow({ Title = "Sutz UI", Subtitle = "Admin Panel" })
local Tab = Window:AddTab("Visuals")
local Box = Tab:AddLeftGroupbox("Crosshair")

Box:AddToggle("Crosshair", { Text = "Enable Crosshair", Default = true, Callback = print })
Box:AddSlider("Size", { Text = "Crosshair Size", Min = 0, Max = 100, Default = 7, Suffix = "px" })
```

In your own Roblox game, put `SutzUI.lua` in a ModuleScript and use `require` for the first line. LocalScripts cannot use `loadstring`.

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

Right Shift hides the menu. On phones there is a Menu button.

The menu only draws controls. Anything that matters, like giving items, must be checked on the server.

Tests: `bash tests/test.sh`

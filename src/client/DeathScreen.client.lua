-- Individual elimination screen. The server owns the 10-second auto-respawn timer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local actionRemote = ReplicatedStorage:WaitForChild("MadWheelDeathAction")
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelDeathScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local shade = Instance.new("Frame")
shade.Size = UDim2.fromScale(1, 1)
shade.BackgroundColor3 = Color3.fromRGB(5, 8, 13)
shade.BackgroundTransparency = 0.22
shade.BorderSizePixel = 0
shade.Parent = gui

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0.84, 0, 0, 286)
panel.BackgroundColor3 = Color3.fromRGB(19, 26, 37)
panel.BorderSizePixel = 0
panel.Parent = shade
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 18)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 190, 215)
stroke.Transparency = 0.2
stroke.Thickness = 2
stroke.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -32, 0, 54)
title.Position = UDim2.fromOffset(16, 20)
title.BackgroundTransparency = 1
title.Text = "ELIMINATED"
title.TextColor3 = Color3.fromRGB(255, 105, 90)
title.TextSize = 30
title.Font = Enum.Font.GothamBlack
title.Parent = panel

local countdown = Instance.new("TextLabel")
countdown.Size = UDim2.new(1, -32, 0, 54)
countdown.Position = UDim2.fromOffset(16, 78)
countdown.BackgroundTransparency = 1
countdown.Text = "RESPAWNING IN 10"
countdown.TextColor3 = Color3.fromRGB(245, 248, 252)
countdown.TextSize = 20
countdown.Font = Enum.Font.GothamBold
countdown.Parent = panel

local function makeButton(name, text, y, color)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = UDim2.new(1, -40, 0, 52)
    button.Position = UDim2.fromOffset(20, y)
    button.BackgroundColor3 = color
    button.BorderSizePixel = 0
    button.Text = text
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 16
    button.Font = Enum.Font.GothamBold
    button.Parent = panel
    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 11)
    return button
end

local respawn = makeButton("Respawn", "RESPAWN NOW", 144, Color3.fromRGB(0, 145, 170))
local lobby = makeButton("ReturnToLobby", "RETURN TO LOBBY", 204, Color3.fromRGB(55, 67, 85))
respawn.Activated:Connect(function()
    respawn.Active = false
    lobby.Active = false
    actionRemote:FireServer("respawn")
end)
lobby.Activated:Connect(function()
    respawn.Active = false
    lobby.Active = false
    actionRemote:FireServer("lobby")
end)

local serverDeathSignal = false
local refresh
actionRemote.OnClientEvent:Connect(function(action)
    if action == "died" then
        serverDeathSignal = true
        if refresh then refresh() end
    end
end)

refresh = function()
    gui.Enabled = (serverDeathSignal or player:GetAttribute("Eliminated") == true)
        and player:GetAttribute("InLobby") ~= true
    if gui.Enabled then
        respawn.Active = true
        lobby.Active = true
    else
        serverDeathSignal = false
    end
end

RunService.RenderStepped:Connect(function()
    if not gui.Enabled then return end
    local eliminatedAt = player:GetAttribute("EliminatedAt") or Workspace:GetServerTimeNow()
    local remaining = math.max(0, 10 - (Workspace:GetServerTimeNow() - eliminatedAt))
    if remaining > 0 then
        countdown.Text = "RESPAWNING IN " .. tostring(math.ceil(remaining))
    else
        countdown.Text = "RESPAWNING..."
    end
end)

player:GetAttributeChangedSignal("Eliminated"):Connect(refresh)
player:GetAttributeChangedSignal("InLobby"):Connect(refresh)
refresh()

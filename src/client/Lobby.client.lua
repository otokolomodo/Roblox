-- Full-screen MadWheel lobby. All menu controls are transparent overlays on the 3D scene.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local requestPlay = ReplicatedStorage:WaitForChild("RequestPlay")
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelLobby"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Parent = playerGui

local function button(parent, name, text, size, position, color)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = size
    b.Position = position
    b.BackgroundColor3 = color
    b.BackgroundTransparency = 0.12
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextScaled = true
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = true
    b.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 12)
    c.Parent = b
    return b
end

local top = Instance.new("Frame")
top.Name = "TopOverlay"
top.Size = UDim2.new(1, 0, 0, 54)
top.Position = UDim2.fromOffset(0, 0)
top.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
top.BackgroundTransparency = 0.38
top.BorderSizePixel = 0
top.Parent = gui

local brand = Instance.new("TextLabel")
brand.Size = UDim2.fromOffset(190, 42)
brand.Position = UDim2.fromOffset(14, 5)
brand.BackgroundTransparency = 1
brand.Text = "MADWHEEL"
brand.TextColor3 = Color3.new(1, 1, 1)
brand.TextScaled = true
brand.Font = Enum.Font.GothamBlack
brand.TextXAlignment = Enum.TextXAlignment.Left
brand.Parent = top

local menu = Instance.new("Frame")
menu.Name = "MenuOverlay"
menu.AnchorPoint = Vector2.new(0.5, 1)
menu.Position = UDim2.new(0.5, 0, 1, 0)
menu.Size = UDim2.new(1, 0, 0, 62)
menu.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
menu.BackgroundTransparency = 0.35
menu.BorderSizePixel = 0
menu.Parent = gui

local menuLayout = Instance.new("UIListLayout")
menuLayout.FillDirection = Enum.FillDirection.Horizontal
menuLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
menuLayout.VerticalAlignment = Enum.VerticalAlignment.Center
menuLayout.Padding = UDim.new(0, 8)
menuLayout.Parent = menu

local loadoutButton = button(menu, "Loadout", "LOADOUT", UDim2.fromOffset(112, 42), UDim2.new(), Color3.fromRGB(49, 65, 88))
local settingButton = button(menu, "Setting", "SETTING", UDim2.fromOffset(112, 42), UDim2.new(), Color3.fromRGB(49, 65, 88))
local storeButton = button(menu, "Store", "STORE", UDim2.fromOffset(112, 42), UDim2.new(), Color3.fromRGB(49, 65, 88))

local playButton = button(gui, "Play", "PLAY  ▶", UDim2.fromOffset(176, 64), UDim2.new(0, 18, 1, -78), Color3.fromRGB(205, 66, 46))
local info = Instance.new("TextLabel")
info.Name = "LoadoutSummary"
info.AnchorPoint = Vector2.new(0, 1)
info.Position = UDim2.new(0, 18, 1, -150)
info.Size = UDim2.new(0, 260, 0, 58)
info.BackgroundTransparency = 1
info.TextColor3 = Color3.new(1, 1, 1)
info.TextStrokeTransparency = 0.35
info.TextWrapped = true
info.TextScaled = true
info.Font = Enum.Font.GothamSemibold
info.TextXAlignment = Enum.TextXAlignment.Left
info.Parent = gui

local function refreshSummary()
    info.Text = string.format("%s\n%s", tostring(player:GetAttribute("SelectedVehicle") or "Lawnmower"), tostring(player:GetAttribute("SelectedWeapon") or "Dual Swords"))
end
player:GetAttributeChangedSignal("SelectedVehicle"):Connect(refreshSummary)
player:GetAttributeChangedSignal("SelectedWeapon"):Connect(refreshSummary)
refreshSummary()

local function openPage(pageName)
    local event = ReplicatedStorage:FindFirstChild("OpenMadWheelPage")
    if event then event:Fire(pageName) end
end
loadoutButton.Activated:Connect(function() openPage("Loadout") end)
settingButton.Activated:Connect(function() openPage("Setting") end)
storeButton.Activated:Connect(function() openPage("Store") end)

playButton.Activated:Connect(function()
    playButton.Active = false
    playButton.Text = "ENTERING..."
    requestPlay:FireServer()
end)

local function refreshState()
    local inLobby = player:GetAttribute("InLobby") == true
    gui.Enabled = inLobby
end
player:GetAttributeChangedSignal("InLobby"):Connect(refreshState)
Workspace:GetAttributeChangedSignal("MatchState"):Connect(refreshState)
refreshState()

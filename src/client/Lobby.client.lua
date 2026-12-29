-- Full-screen MadWheel lobby. All menu controls are transparent overlays on the 3D scene.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local camera = Workspace.CurrentCamera

local player = Players.LocalPlayer
local requestPlay = ReplicatedStorage:WaitForChild("RequestPlay")
local openPage = ReplicatedStorage:WaitForChild("OpenMadWheelPage")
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
brand.Size = UDim2.fromOffset(88, 42)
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
menu.AnchorPoint = Vector2.new(1, 0)
menu.Position = UDim2.new(1, -8, 0, 0)
menu.Size = UDim2.fromOffset(246, 54)
menu.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
menu.BackgroundTransparency = 1
menu.BorderSizePixel = 0
menu.Parent = gui

local menuLayout = Instance.new("UIListLayout")
menuLayout.FillDirection = Enum.FillDirection.Horizontal
menuLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
menuLayout.VerticalAlignment = Enum.VerticalAlignment.Center
menuLayout.Padding = UDim.new(0, 5)
menuLayout.Parent = menu

local loadoutButton = button(menu, "Loadout", "LOADOUT", UDim2.fromOffset(78, 38), UDim2.new(), Color3.fromRGB(49, 65, 88))
local settingButton = button(menu, "Setting", "SETTING", UDim2.fromOffset(78, 38), UDim2.new(), Color3.fromRGB(49, 65, 88))
local storeButton = button(menu, "Store", "STORE", UDim2.fromOffset(78, 38), UDim2.new(), Color3.fromRGB(49, 65, 88))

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

local function openLobbyPage(pageName)
    openPage:Fire(pageName)
end
loadoutButton.Activated:Connect(function() openLobbyPage("Loadout") end)
settingButton.Activated:Connect(function() openLobbyPage("Setting") end)
storeButton.Activated:Connect(function() openLobbyPage("Store") end)

local popup = Instance.new("Frame")
popup.Name = "CenterPopup"
popup.AnchorPoint = Vector2.new(0.5, 0.5)
popup.Position = UDim2.fromScale(0.5, 0.5)
popup.Size = UDim2.new(0.78, 0, 0.62, 0)
popup.BackgroundColor3 = Color3.fromRGB(20, 25, 35)
popup.BackgroundTransparency = 0.06
popup.Visible = false
popup.ZIndex = 50
popup.Parent = gui
Instance.new("UICorner", popup).CornerRadius = UDim.new(0, 16)
local popupTitle = Instance.new("TextLabel")
popupTitle.Size = UDim2.new(1, -70, 0, 48)
popupTitle.Position = UDim2.fromOffset(18, 12)
popupTitle.BackgroundTransparency = 1
popupTitle.TextColor3 = Color3.new(1, 1, 1)
popupTitle.TextXAlignment = Enum.TextXAlignment.Left
popupTitle.TextScaled = true
popupTitle.Font = Enum.Font.GothamBlack
popupTitle.ZIndex = 51
popupTitle.Parent = popup
local popupBody = Instance.new("TextLabel")
popupBody.Size = UDim2.new(1, -36, 1, -90)
popupBody.Position = UDim2.fromOffset(18, 66)
popupBody.BackgroundTransparency = 1
popupBody.TextColor3 = Color3.fromRGB(215, 222, 235)
popupBody.TextWrapped = true
popupBody.TextScaled = true
popupBody.Font = Enum.Font.Gotham
popupBody.ZIndex = 51
popupBody.Parent = popup
local closeButton = button(popup, "Close", "✕", UDim2.fromOffset(42, 42), UDim2.new(1, -54, 0, 10), Color3.fromRGB(130, 55, 48))
closeButton.ZIndex = 52
closeButton.Activated:Connect(function() popup.Visible = false end)
openPage.Event:Connect(function(pageName)
    if pageName == "Loadout" then return end
    popupTitle.Text = string.upper(pageName)
    if pageName == "Setting" then
        popupBody.Text = "SETTINGS\n\nAudio and camera options will be configured here. Your lobby scene remains visible behind this window."
    else
        popupBody.Text = "MADWHEEL STORE\n\nCosmetics and vehicle skins will appear here. No gameplay advantages will be sold."
    end
    popup.Visible = true
end)

playButton.Activated:Connect(function()
    playButton.Active = false
    playButton.Text = "ENTERING..."
    requestPlay:FireServer()
end)

local function updateLobbyCamera()
    -- Keep the lobby character controllable and let the default camera follow it.
    camera.CameraType = Enum.CameraType.Custom
    camera.FieldOfView = 70
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        camera.CameraSubject = humanoid
        humanoid.PlatformStand = false
        humanoid.Sit = false
        humanoid.AutoRotate = true
        humanoid.WalkSpeed = 16
        humanoid.JumpPower = 50
    end
end

local function refreshState()
    local inLobby = player:GetAttribute("InLobby") == true
    gui.Enabled = inLobby
    if inLobby then
        playButton.Active = true
        playButton.Text = "PLAY  ▶"
        updateLobbyCamera()
    else
        camera.CameraType = Enum.CameraType.Custom
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then camera.CameraSubject = humanoid end
    end
end
player:GetAttributeChangedSignal("InLobby"):Connect(refreshState)
player:GetAttributeChangedSignal("LobbySlotX"):Connect(refreshState)
player.CharacterAdded:Connect(function(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if player:GetAttribute("InLobby") == true then
        updateLobbyCamera()
    elseif humanoid then
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = humanoid
    end
end)
Workspace:GetAttributeChangedSignal("MatchState"):Connect(refreshState)
refreshState()

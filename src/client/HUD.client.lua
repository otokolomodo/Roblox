-- Responsive combat HUD with separate driver HP and vehicle durability.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "StatusPanel"
panel.Size = UDim2.fromOffset(252, 126)
panel.Position = UDim2.fromOffset(12, 12)
panel.BackgroundColor3 = Color3.fromRGB(15, 21, 31)
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 13)
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(92, 125, 150)
panelStroke.Transparency = 0.5
panelStroke.Thickness = 1.5
panelStroke.Parent = panel

local header = Instance.new("TextLabel")
header.Size = UDim2.new(1, -18, 0, 20)
header.Position = UDim2.fromOffset(9, 5)
header.BackgroundTransparency = 1
header.Text = "MADWHEEL  /  COMBAT STATUS"
header.TextColor3 = Color3.fromRGB(110, 220, 235)
header.TextSize = 11
header.Font = Enum.Font.GothamBlack
header.TextXAlignment = Enum.TextXAlignment.Left
header.Parent = panel

local function makeLabel(name, text, y)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Size = UDim2.new(1, -18, 0, 17)
    label.Position = UDim2.fromOffset(9, y)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(240, 244, 249)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextSize = 12
    label.Font = Enum.Font.GothamSemibold
    label.Parent = panel
    return label
end

local function makeBar(name, y, color)
    local background = Instance.new("Frame")
    background.Name = name .. "Background"
    background.Size = UDim2.new(1, -18, 0, 9)
    background.Position = UDim2.fromOffset(9, y)
    background.BackgroundColor3 = Color3.fromRGB(48, 56, 68)
    background.BorderSizePixel = 0
    background.Parent = panel
    Instance.new("UICorner", background).CornerRadius = UDim.new(1, 0)
    local fill = Instance.new("Frame")
    fill.Name = name .. "Fill"
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = color
    fill.BorderSizePixel = 0
    fill.Parent = background
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
    return fill
end

local hpLabel = makeLabel("HPLabel", "DRIVER HP  100 / 100", 27)
local hpBar = makeBar("HP", 45, Color3.fromRGB(70, 205, 115))
local durabilityLabel = makeLabel("DurabilityLabel", "VEHICLE  100 / 100", 60)
local durabilityBar = makeBar("Durability", 78, Color3.fromRGB(55, 185, 220))
local status = makeLabel("MatchStatus", "WAITING FOR PLAYERS", 95)
status.TextColor3 = Color3.fromRGB(185, 198, 214)
status.TextSize = 10

local function setBar(fill, value, maximum, goodColor)
    local ratio = maximum > 0 and math.clamp(value / maximum, 0, 1) or 0
    fill.Size = UDim2.fromScale(ratio, 1)
    if ratio <= 0.25 then
        fill.BackgroundColor3 = Color3.fromRGB(235, 75, 65)
    elseif ratio <= 0.5 then
        fill.BackgroundColor3 = Color3.fromRGB(240, 170, 65)
    else
        fill.BackgroundColor3 = goodColor
    end
end

local function updateLayout()
    local camera = Workspace.CurrentCamera
    if not camera then return end
    local width = math.clamp(camera.ViewportSize.X * 0.68, 220, 270)
    panel.Size = UDim2.fromOffset(width, 126)
end

local function refresh()
    gui.Enabled = player:GetAttribute("InLobby") ~= true
    local hp = player:GetAttribute("DriverHP") or 100
    local maxHp = 100
    local durability = player:GetAttribute("VehicleDurability") or 0
    local maxDurability = player:GetAttribute("VehicleDurabilityMax") or 100
    hpLabel.Text = string.format("DRIVER HP  %d / %d", math.floor(hp), maxHp)
    durabilityLabel.Text = string.format("VEHICLE  %d / %d", math.floor(durability), maxDurability)
    setBar(hpBar, hp, maxHp, Color3.fromRGB(70, 205, 115))
    setBar(durabilityBar, durability, maxDurability, Color3.fromRGB(55, 185, 220))

    if player:GetAttribute("VehicleDestroyed") then
        status.Text = "ON FOOT  /  VEHICLE DESTROYED"
    elseif player:GetAttribute("LastSurvivor") then
        status.Text = "LAST SURVIVOR"
    else
        status.Text = string.upper(tostring(Workspace:GetAttribute("MatchState") or "WAITING"))
    end
end

player:GetAttributeChangedSignal("InLobby"):Connect(refresh)
for _, attribute in ipairs({"DriverHP", "VehicleDurability", "VehicleDurabilityMax", "VehicleDestroyed", "LastSurvivor"}) do
    player:GetAttributeChangedSignal(attribute):Connect(refresh)
end
Workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateLayout)
end

local function bindCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid then
        humanoid.HealthChanged:Connect(function(health)
            hpLabel.Text = string.format("DRIVER HP  %d / %d", math.floor(health), 100)
            setBar(hpBar, health, 100, Color3.fromRGB(70, 205, 115))
        end)
    end
end

player.CharacterAdded:Connect(bindCharacter)
if player.Character then bindCharacter(player.Character) end
updateLayout()
refresh()

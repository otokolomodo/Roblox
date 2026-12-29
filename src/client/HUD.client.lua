-- Compact mobile HUD showing driver HP separately from vehicle durability.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(238, 104)
panel.Position = UDim2.fromOffset(10, 10)
panel.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
panel.BackgroundTransparency = 0.18
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel

local function makeLabel(name, text, y, height)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Size = UDim2.new(1, -16, 0, height)
    label.Position = UDim2.fromOffset(8, y)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(245, 245, 245)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextScaled = true
    label.Font = Enum.Font.GothamSemibold
    label.Parent = panel
    return label
end

local function makeBar(name, y, color)
    local background = Instance.new("Frame")
    background.Name = name .. "Background"
    background.Size = UDim2.new(1, -16, 0, 10)
    background.Position = UDim2.fromOffset(8, y)
    background.BackgroundColor3 = Color3.fromRGB(55, 60, 70)
    background.BorderSizePixel = 0
    background.Parent = panel

    local fill = Instance.new("Frame")
    fill.Name = name .. "Fill"
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = color
    fill.BorderSizePixel = 0
    fill.Parent = background
    return fill
end

local hpLabel = makeLabel("HPLabel", "DRIVER HP  100 / 100", 5, 20)
local hpBar = makeBar("HP", 27, Color3.fromRGB(70, 205, 115))
local durabilityLabel = makeLabel("DurabilityLabel", "VEHICLE  100 / 100", 42, 20)
local durabilityBar = makeBar("Durability", 64, Color3.fromRGB(65, 165, 220))
local status = makeLabel("MatchStatus", "WAITING FOR PLAYERS", 80, 18)

local function setBar(fill, value, maximum)
    local ratio = maximum > 0 and math.clamp(value / maximum, 0, 1) or 0
    fill.Size = UDim2.fromScale(ratio, 1)
end

local function refresh()
    gui.Enabled = player:GetAttribute("InLobby") ~= true
    local hp = player:GetAttribute("DriverHP") or 100
    local maxHp = 100
    local durability = player:GetAttribute("VehicleDurability") or 0
    local maxDurability = player:GetAttribute("VehicleDurabilityMax") or 100
    hpLabel.Text = string.format("DRIVER HP  %d / %d", math.floor(hp), maxHp)
    durabilityLabel.Text = string.format("VEHICLE  %d / %d", math.floor(durability), maxDurability)
    setBar(hpBar, hp, maxHp)
    setBar(durabilityBar, durability, maxDurability)

    if player:GetAttribute("VehicleDestroyed") then
        status.Text = "ON FOOT - VEHICLE DESTROYED"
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

local function bindCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid then
        humanoid.HealthChanged:Connect(function(health)
            hpLabel.Text = string.format("DRIVER HP  %d / %d", math.floor(health), 100)
            setBar(hpBar, health, 100)
        end)
    end
end

player.CharacterAdded:Connect(bindCharacter)
if player.Character then bindCharacter(player.Character) end
refresh()

-- Touch-first loadout selector sized to fit both portrait and landscape mobile screens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("SelectLoadout")

local vehicles = {
    {"Wheelchair", "Wheelchair"},
    {"TrashCan", "Trash Can"},
    {"Lawnmower", "Lawnmower"},
    {"GamingChair", "Gaming Chair"},
    {"SittingCloset", "Sitting Closet"},
    {"ShoppingCart", "Shopping Cart"},
}
local weapons = {
    {"DualSwords", "Dual Swords"},
    {"DualAxes", "Dual Axes"},
    {"Staff", "Two-Handed Staff"},
    {"Lasso", "Lasso"},
}

local selectedVehicle = player:GetAttribute("SelectedVehicle") or "Lawnmower"
local selectedWeapon = player:GetAttribute("SelectedWeapon") or "DualSwords"

local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelLoadout"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromScale(0.94, 0.94)
panel.Position = UDim2.fromScale(0.03, 0.03)
panel.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
panel.BackgroundTransparency = 0.06
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 34)
title.Position = UDim2.fromOffset(10, 5)
title.BackgroundTransparency = 1
title.Text = "MADWHEEL  •  LOADOUT"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextScaled = true
title.Font = Enum.Font.GothamBold
title.Parent = panel

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 28)
status.Position = UDim2.fromOffset(10, 40)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(170, 220, 235)
status.TextScaled = true
status.Font = Enum.Font.Gotham
status.Parent = panel

local function makeButton(text, position, size)
    local button = Instance.new("TextButton")
    button.Size = size
    button.Position = position
    button.BackgroundColor3 = Color3.fromRGB(52, 62, 78)
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.Text = text
    button.TextScaled = true
    button.Font = Enum.Font.GothamSemibold
    button.AutoButtonColor = true
    button.Parent = panel
    local buttonCorner = Instance.new("UICorner")
    buttonCorner.CornerRadius = UDim.new(0, 8)
    buttonCorner.Parent = button
    return button
end

local function makeHeader(text, x)
    local header = Instance.new("TextLabel")
    header.Size = UDim2.new(0.44, 0, 0, 24)
    header.Position = UDim2.new(x, 0, 0, 76)
    header.BackgroundTransparency = 1
    header.Text = text
    header.TextColor3 = Color3.fromRGB(255, 210, 110)
    header.TextScaled = true
    header.Font = Enum.Font.GothamBold
    header.Parent = panel
end

local function refreshStatus()
    status.Text = "Vehicle: " .. selectedVehicle .. "  |  Weapon: " .. selectedWeapon
end

makeHeader("VEHICLE", 0.04)
makeHeader("WEAPON", 0.52)

for index, item in ipairs(vehicles) do
    local button = makeButton(
        item[2],
        UDim2.new(0.04, 0, 0, 105 + (index - 1) * 30),
        UDim2.new(0.44, 0, 0, 27)
    )
    button.Activated:Connect(function()
        selectedVehicle = item[1]
        refreshStatus()
    end)
end

for index, item in ipairs(weapons) do
    local button = makeButton(
        item[2],
        UDim2.new(0.52, 0, 0, 105 + (index - 1) * 40),
        UDim2.new(0.44, 0, 0, 34)
    )
    button.Activated:Connect(function()
        selectedWeapon = item[1]
        refreshStatus()
    end)
end

local deploy = makeButton(
    "MASUK ARENA",
    UDim2.new(0.2, 0, 1, -46),
    UDim2.new(0.6, 0, 0, 40)
)
deploy.BackgroundColor3 = Color3.fromRGB(0, 145, 170)
deploy.Activated:Connect(function()
    event:FireServer(selectedVehicle, selectedWeapon)
    panel.Visible = false
end)

Workspace:GetAttributeChangedSignal("MatchState"):Connect(function()
    local state = Workspace:GetAttribute("MatchState")
    if state == "Finished" then
        panel.Visible = true
        status.Text = "RONDE SELESAI - PILIH LOADOUT BERIKUTNYA"
    elseif state == "Active" then
        panel.Visible = false
        refreshStatus()
    end
end)

refreshStatus()

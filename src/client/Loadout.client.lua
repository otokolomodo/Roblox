-- Touch-first loadout selector. Server validates all selections.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
panel.Size = UDim2.fromScale(0.9, 0.72)
panel.Position = UDim2.fromScale(0.05, 0.14)
panel.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
panel.BackgroundTransparency = 0.08
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 44)
title.Position = UDim2.fromOffset(10, 6)
title.BackgroundTransparency = 1
title.Text = "MADWHEEL  •  LOADOUT"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextScaled = true
title.Font = Enum.Font.GothamBold
title.Parent = panel

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 34)
status.Position = UDim2.fromOffset(10, 50)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(170, 220, 235)
status.TextScaled = true
status.Font = Enum.Font.Gotham
status.Parent = panel

local function makeButton(parent, text, position, size)
    local button = Instance.new("TextButton")
    button.Size = size
    button.Position = position
    button.BackgroundColor3 = Color3.fromRGB(52, 62, 78)
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.Text = text
    button.TextScaled = true
    button.Font = Enum.Font.GothamSemibold
    button.AutoButtonColor = true
    button.Parent = parent
    local buttonCorner = Instance.new("UICorner")
    buttonCorner.CornerRadius = UDim.new(0, 8)
    buttonCorner.Parent = button
    return button
end

local function refreshStatus()
    status.Text = "Vehicle: " .. selectedVehicle .. "    |    Weapon: " .. selectedWeapon
end

local vehicleHeader = Instance.new("TextLabel")
vehicleHeader.Size = UDim2.new(1, -20, 0, 26)
vehicleHeader.Position = UDim2.fromOffset(10, 88)
vehicleHeader.BackgroundTransparency = 1
vehicleHeader.Text = "PILIH KENDARAAN"
vehicleHeader.TextColor3 = Color3.fromRGB(255, 210, 110)
vehicleHeader.TextScaled = true
vehicleHeader.Font = Enum.Font.GothamBold
vehicleHeader.Parent = panel

for index, item in ipairs(vehicles) do
    local column = (index - 1) % 2
    local row = math.floor((index - 1) / 2)
    local button = makeButton(
        panel,
        item[2],
        UDim2.new(0.04 + column * 0.48, 0, 0, 120 + row * 46),
        UDim2.new(0.44, 0, 0, 40)
    )
    button.Activated:Connect(function()
        selectedVehicle = item[1]
        refreshStatus()
    end)
end

local weaponHeader = Instance.new("TextLabel")
weaponHeader.Size = UDim2.new(1, -20, 0, 26)
weaponHeader.Position = UDim2.fromOffset(10, 266)
weaponHeader.BackgroundTransparency = 1
weaponHeader.Text = "PILIH SENJATA"
weaponHeader.TextColor3 = Color3.fromRGB(255, 210, 110)
weaponHeader.TextScaled = true
weaponHeader.Font = Enum.Font.GothamBold
weaponHeader.Parent = panel

for index, item in ipairs(weapons) do
    local column = (index - 1) % 2
    local row = math.floor((index - 1) / 2)
    local button = makeButton(
        panel,
        item[2],
        UDim2.new(0.04 + column * 0.48, 0, 0, 294 + row * 44),
        UDim2.new(0.44, 0, 0, 38)
    )
    button.Activated:Connect(function()
        selectedWeapon = item[1]
        refreshStatus()
    end)
end

local deploy = makeButton(
    panel,
    "MASUK ARENA",
    UDim2.new(0.2, 0, 1, -54),
    UDim2.new(0.6, 0, 0, 44)
)
deploy.BackgroundColor3 = Color3.fromRGB(0, 145, 170)
deploy.Activated:Connect(function()
    event:FireServer(selectedVehicle, selectedWeapon)
    panel.Visible = false
end)

refreshStatus()

local Workspace = game:GetService("Workspace")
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

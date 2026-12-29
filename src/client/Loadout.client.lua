-- Two-column loadout selection: controls on the left, live character preview on the right.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("SelectLoadout")
local playerGui = player:WaitForChild("PlayerGui")
local vehicles = {
    {"Wheelchair", "Wheelchair"}, {"TrashCan", "Trash Can"}, {"Lawnmower", "Lawnmower"},
    {"GamingChair", "Gaming Chair"}, {"SittingCloset", "Sitting Closet"}, {"ShoppingCart", "Shopping Cart"},
}
local weapons = {{"DualSwords", "Dual Swords"}, {"DualAxes", "Dual Axes"}, {"Staff", "Two-Handed Staff"}, {"Lasso", "Lasso"}}
local selectedVehicle = player:GetAttribute("SelectedVehicle") or "Lawnmower"
local selectedWeapon = player:GetAttribute("SelectedWeapon") or "DualSwords"

local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelLoadout"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Enabled = false
gui.Parent = playerGui

local background = Instance.new("Frame")
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(13, 17, 25)
background.BackgroundTransparency = 0.08
background.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -30, 0, 48)
title.Position = UDim2.fromOffset(15, 12)
title.BackgroundTransparency = 1
title.Text = "LOADOUT"
title.TextColor3 = Color3.new(1, 1, 1)
title.TextScaled = true
title.Font = Enum.Font.GothamBlack
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = background

local left = Instance.new("ScrollingFrame")
left.Name = "SelectionPanel"
left.Size = UDim2.new(0.43, -18, 1, -142)
left.Position = UDim2.new(0, 16, 0, 70)
left.BackgroundColor3 = Color3.fromRGB(27, 34, 46)
left.BackgroundTransparency = 0.08
left.BorderSizePixel = 0
left.ScrollBarThickness = 5
left.CanvasSize = UDim2.new(0, 0, 0, 590)
left.Parent = background
Instance.new("UICorner", left).CornerRadius = UDim.new(0, 12)

local right = Instance.new("Frame")
right.Name = "Preview"
right.Size = UDim2.new(0.57, -18, 1, -142)
right.Position = UDim2.new(0.43, 2, 0, 70)
right.BackgroundColor3 = Color3.fromRGB(34, 43, 58)
right.BackgroundTransparency = 0.05
right.BorderSizePixel = 0
right.Parent = background
Instance.new("UICorner", right).CornerRadius = UDim.new(0, 12)

local previewTitle = Instance.new("TextLabel")
previewTitle.Size = UDim2.new(1, -20, 0, 42)
previewTitle.Position = UDim2.fromOffset(10, 12)
previewTitle.BackgroundTransparency = 1
previewTitle.Text = "CHARACTER + VEHICLE PREVIEW"
previewTitle.TextColor3 = Color3.new(1, 1, 1)
previewTitle.TextScaled = true
previewTitle.Font = Enum.Font.GothamBold
previewTitle.Parent = right

local viewport = Instance.new("ViewportFrame")
viewport.Name = "CharacterPreview"
viewport.Size = UDim2.new(1, -20, 0.68, 0)
viewport.Position = UDim2.new(0, 10, 0, 58)
viewport.BackgroundColor3 = Color3.fromRGB(20, 26, 37)
viewport.BorderSizePixel = 0
viewport.Parent = right
Instance.new("UICorner", viewport).CornerRadius = UDim.new(0, 10)
local camera = Instance.new("Camera")
camera.Parent = viewport
viewport.CurrentCamera = camera

local function refreshPreview()
    for _, child in ipairs(viewport:GetChildren()) do
        if child:IsA("Model") then child:Destroy() end
    end
    local character = player.Character
    if character then
        local previousArchivable = character.Archivable
        character.Archivable = true
        local clone = character:Clone()
        character.Archivable = previousArchivable
        if clone then
            clone.Name = "PreviewCharacter"
            for _, item in ipairs(clone:GetDescendants()) do
                if item:IsA("Script") or item:IsA("LocalScript") then item:Destroy() end
                if item:IsA("BasePart") then item.Anchored = true; item.CanCollide = false end
            end
            clone.Parent = viewport
            clone:PivotTo(CFrame.new(-2.6, 0, 0) * CFrame.Angles(0, math.rad(180), 0))
        end
    end
    local showcase = Workspace:FindFirstChild("MadWheelShowcase_" .. player.UserId)
    if showcase then
        local vehicleClone = showcase:Clone()
        vehicleClone.Name = "PreviewVehicle"
        for _, item in ipairs(vehicleClone:GetDescendants()) do
            if item:IsA("BasePart") then item.Anchored = true; item.CanCollide = false; item.CanTouch = false end
            if item:IsA("Script") or item:IsA("LocalScript") then item:Destroy() end
        end
        vehicleClone.Parent = viewport
        vehicleClone:PivotTo(CFrame.new(2.7, 0, 0) * CFrame.Angles(0, math.rad(180), 0))
    end
    camera.CFrame = CFrame.lookAt(Vector3.new(0, 4.5, 14), Vector3.new(0, 2.4, 0))
end

local previewText = Instance.new("TextLabel")
previewText.Size = UDim2.new(1, -20, 0, 60)
previewText.Position = UDim2.new(0, 10, 1, -70)
previewText.BackgroundTransparency = 1
previewText.TextColor3 = Color3.fromRGB(220, 226, 238)
previewText.TextWrapped = true
previewText.TextScaled = true
previewText.Font = Enum.Font.GothamSemibold
previewText.Parent = right

local function refreshText()
    previewText.Text = "VEHICLE: " .. selectedVehicle .. "   |   WEAPON: " .. selectedWeapon .. "\nSAVE LOADOUT TO APPLY CHANGES"
end

local function makeLabel(text, y)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 0, 26)
    label.Position = UDim2.fromOffset(10, y)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(255, 205, 105)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = left
end

local function makeChoice(text, y, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 42)
    b.Position = UDim2.fromOffset(10, y)
    b.BackgroundColor3 = Color3.fromRGB(58, 72, 94)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Text = text
    b.TextScaled = true
    b.Font = Enum.Font.GothamSemibold
    b.Parent = left
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    b.Activated:Connect(callback)
end

makeLabel("VEHICLES", 12)
for i, item in ipairs(vehicles) do
    makeChoice(item[2], 42 + (i - 1) * 48, function()
        selectedVehicle = item[1]
        refreshText()
    end)
end
makeLabel("WEAPONS", 345)
for i, item in ipairs(weapons) do
    makeChoice(item[2], 375 + (i - 1) * 48, function()
        selectedWeapon = item[1]
        refreshText()
    end)
end

local back = Instance.new("TextButton")
back.Name = "Back"
back.Size = UDim2.fromOffset(110, 48)
back.Position = UDim2.new(0, 16, 1, -58)
back.BackgroundColor3 = Color3.fromRGB(75, 82, 96)
back.Text = "← BACK"
back.TextColor3 = Color3.new(1, 1, 1)
back.TextScaled = true
back.Font = Enum.Font.GothamBold
back.Parent = background
Instance.new("UICorner", back).CornerRadius = UDim.new(0, 10)

local confirm = Instance.new("TextButton")
confirm.Name = "ConfirmLoadout"
confirm.Size = UDim2.fromOffset(180, 48)
confirm.AnchorPoint = Vector2.new(1, 0)
confirm.Position = UDim2.new(1, -16, 1, -58)
confirm.BackgroundColor3 = Color3.fromRGB(0, 145, 165)
confirm.Text = "SAVE LOADOUT"
confirm.TextColor3 = Color3.new(1, 1, 1)
confirm.TextScaled = true
confirm.Font = Enum.Font.GothamBold
confirm.Parent = background
Instance.new("UICorner", confirm).CornerRadius = UDim.new(0, 10)

local function close()
    gui.Enabled = false
    local signal = ReplicatedStorage:FindFirstChild("CloseMadWheelPage")
    if signal then signal:Fire() end
end
back.Activated:Connect(close)
confirm.Activated:Connect(function()
    event:FireServer(selectedVehicle, selectedWeapon)
    close()
end)

local openSignal = ReplicatedStorage:WaitForChild("OpenMadWheelPage")
openSignal.Event:Connect(function(page)
    if page == "Loadout" then
        selectedVehicle = player:GetAttribute("SelectedVehicle") or selectedVehicle
        selectedWeapon = player:GetAttribute("SelectedWeapon") or selectedWeapon
        refreshText()
        refreshPreview()
        gui.Enabled = true
    end
end)
refreshText()

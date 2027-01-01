-- Contextual touch controls for vehicle skills and the lasso.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local skillEvent = ReplicatedStorage:FindFirstChild("UseVehicleSkill")
local lassoEvent = ReplicatedStorage:FindFirstChild("UseLasso")

local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelCombatControls"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = player:WaitForChild("PlayerGui")

local function makeActionButton(name, text, position, color)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = UDim2.fromOffset(116, 58)
    button.Position = position
    button.AnchorPoint = Vector2.new(1, 1)
    button.BackgroundColor3 = color
    button.BackgroundTransparency = 0.12
    button.Text = text
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextScaled = true
    button.Font = Enum.Font.GothamBold
    button.Visible = false
    button.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = button
    return button
end

local skillButton = makeActionButton("SkillButton", "SKILL", UDim2.new(1, -18, 1, -22), Color3.fromRGB(0, 135, 170))
local lassoButton = makeActionButton("LassoButton", "LASSO", UDim2.new(1, -18, 1, -92), Color3.fromRGB(170, 105, 25))

skillButton.Activated:Connect(function()
    if skillEvent and skillEvent:IsA("RemoteEvent") then skillEvent:FireServer() end
end)

lassoButton.Activated:Connect(function()
    if lassoEvent and lassoEvent:IsA("RemoteEvent") then lassoEvent:FireServer() end
end)

local function refresh()
    local inMatch = player:GetAttribute("InLobby") ~= true
    skillButton.Visible = skillEvent ~= nil and inMatch and player:GetAttribute("ActiveSkill") ~= nil
    lassoButton.Visible = lassoEvent ~= nil and inMatch and player:GetAttribute("SelectedWeapon") == "Lasso"
end

player:GetAttributeChangedSignal("InLobby"):Connect(refresh)
player:GetAttributeChangedSignal("ActiveSkill"):Connect(refresh)
player:GetAttributeChangedSignal("SelectedWeapon"):Connect(refresh)
refresh()

-- Camera-heading mode for the Raycer vehicle framework.
-- Driving input itself is Raycer's single Direction2D action (left thumbstick / WASD).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelVehicleControls"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 16
gui.Parent = player:WaitForChild("PlayerGui")

local cameraLock = false
local wasDriving = false

local button = Instance.new("TextButton")
button.Name = "CameraLockToggle"
button.AnchorPoint = Vector2.new(1, 0)
button.Position = UDim2.new(1, -18, 0, 96)
button.Size = UDim2.fromOffset(126, 44)
button.BackgroundColor3 = Color3.fromRGB(28, 38, 53)
button.BackgroundTransparency = 0.08
button.BorderSizePixel = 0
button.TextColor3 = Color3.fromRGB(240, 245, 250)
button.TextSize = 13
button.Font = Enum.Font.GothamBold
button.Text = "CAM LOCK  OFF"
button.Visible = false
button.Parent = gui
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 12)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(110, 135, 160)
stroke.Transparency = 0.35
stroke.Parent = button

local function setCameraLock(enabled)
    cameraLock = enabled
    player:SetAttribute("DriveCameraLock", enabled)
    button.Text = enabled and "CAM LOCK  ON" or "CAM LOCK  OFF"
    button.BackgroundColor3 = enabled and Color3.fromRGB(0, 125, 150) or Color3.fromRGB(28, 38, 53)
end

button.Activated:Connect(function()
    setCameraLock(not cameraLock)
end)

local function isDriving()
    return player:GetAttribute("InLobby") ~= true
        and player:GetAttribute("VehicleDestroyed") ~= true
        and (player:GetAttribute("DriverHP") or 100) > 0
end

RunService.RenderStepped:Connect(function()
    local active = isDriving()
    button.Visible = active
    if active and not wasDriving then
        setCameraLock(false)
    elseif not active and wasDriving then
        setCameraLock(false)
    end
    wasDriving = active
end)

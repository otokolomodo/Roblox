-- MadWheel touch adapter for Raycer: one left joystick, optional camera-heading lock.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelVehicleControls"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 16
gui.Parent = player:WaitForChild("PlayerGui")

local activeTouch = nil
local stickVector = Vector2.zero
local cameraLock = false
local touchControlsDisabled = false
local MAX_RADIUS = 54
local DEADZONE = 0.12
local wasDriving = false

local base = Instance.new("Frame")
base.Name = "MovementJoystick"
base.AnchorPoint = Vector2.new(0, 1)
base.Position = UDim2.new(0, 22, 1, -24)
base.Size = UDim2.fromOffset(148, 148)
base.BackgroundColor3 = Color3.fromRGB(15, 20, 29)
base.BackgroundTransparency = 0.22
base.BorderSizePixel = 0
base.Visible = false
base.Active = true
base.Parent = gui
Instance.new("UICorner", base).CornerRadius = UDim.new(1, 0)
local baseStroke = Instance.new("UIStroke")
baseStroke.Color = Color3.fromRGB(120, 150, 180)
baseStroke.Transparency = 0.35
baseStroke.Thickness = 2
baseStroke.Parent = base

local knob = Instance.new("Frame")
knob.Name = "StickKnob"
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.fromScale(0.5, 0.5)
knob.Size = UDim2.fromOffset(66, 66)
knob.BackgroundColor3 = Color3.fromRGB(0, 185, 210)
knob.BackgroundTransparency = 0.05
knob.BorderSizePixel = 0
knob.Parent = base
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
local knobStroke = Instance.new("UIStroke")
knobStroke.Color = Color3.fromRGB(220, 250, 255)
knobStroke.Thickness = 2
knobStroke.Transparency = 0.2
knobStroke.Parent = knob

local hint = Instance.new("TextLabel")
hint.Name = "JoystickHint"
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.new(0.5, 0, 1, 5)
hint.Size = UDim2.fromOffset(170, 20)
hint.BackgroundTransparency = 1
hint.Text = "DRIVE"
hint.TextColor3 = Color3.fromRGB(230, 238, 248)
hint.TextTransparency = 0.15
hint.TextSize = 12
hint.Font = Enum.Font.GothamBold
hint.Parent = base

local lockButton = Instance.new("TextButton")
lockButton.Name = "CameraLockToggle"
lockButton.AnchorPoint = Vector2.new(1, 0)
lockButton.Position = UDim2.new(1, -18, 0, 96)
lockButton.Size = UDim2.fromOffset(126, 44)
lockButton.BackgroundColor3 = Color3.fromRGB(28, 38, 53)
lockButton.BackgroundTransparency = 0.08
lockButton.BorderSizePixel = 0
lockButton.TextColor3 = Color3.fromRGB(240, 245, 250)
lockButton.TextSize = 13
lockButton.Font = Enum.Font.GothamBold
lockButton.Text = "CAM LOCK  OFF"
lockButton.Visible = false
lockButton.Parent = gui
Instance.new("UICorner", lockButton).CornerRadius = UDim.new(0, 12)
local lockStroke = Instance.new("UIStroke")
lockStroke.Color = Color3.fromRGB(110, 135, 160)
lockStroke.Transparency = 0.35
lockStroke.Parent = lockButton

local function setCameraLock(enabled)
    cameraLock = enabled
    player:SetAttribute("DriveCameraLock", enabled)
    lockButton.Text = enabled and "CAM LOCK  ON" or "CAM LOCK  OFF"
    lockButton.BackgroundColor3 = enabled and Color3.fromRGB(0, 125, 150) or Color3.fromRGB(28, 38, 53)
end

local function publishStick()
    local x = math.abs(stickVector.X) < DEADZONE and 0 or stickVector.X
    local y = math.abs(stickVector.Y) < DEADZONE and 0 or stickVector.Y
    player:SetAttribute("MadWheelTouchX", x)
    player:SetAttribute("MadWheelTouchY", y)
end

local function setStick(screenPosition)
    local centerPosition = base.AbsolutePosition + base.AbsoluteSize / 2
    local delta = Vector2.new(screenPosition.X, screenPosition.Y) - centerPosition
    local clamped = delta.Magnitude > MAX_RADIUS and delta.Unit * MAX_RADIUS or delta
    stickVector = Vector2.new(clamped.X / MAX_RADIUS, -clamped.Y / MAX_RADIUS)
    knob.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
    publishStick()
end

local function resetStick()
    activeTouch = nil
    stickVector = Vector2.zero
    knob.Position = UDim2.fromScale(0.5, 0.5)
    publishStick()
end

base.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch and activeTouch == nil then
        activeTouch = input
        setStick(input.Position)
    end
end)

UserInputService.TouchMoved:Connect(function(input)
    if activeTouch and input == activeTouch then
        setStick(input.Position)
    end
end)

UserInputService.TouchEnded:Connect(function(input)
    if activeTouch and input == activeTouch then
        resetStick()
    end
end)

lockButton.Activated:Connect(function()
    setCameraLock(not cameraLock)
end)

local function isDriving()
    return player:GetAttribute("InLobby") ~= true
        and player:GetAttribute("VehicleDestroyed") ~= true
        and (player:GetAttribute("DriverHP") or 100) > 0
end

RunService.RenderStepped:Connect(function()
    local active = isDriving()
    if UserInputService.TouchEnabled and touchControlsDisabled ~= active then
        touchControlsDisabled = active
        -- Replace Roblox's default movement stick with this single driving stick only while mounted.
        GuiService.TouchControlsEnabled = not active
    end
    base.Visible = active and UserInputService.TouchEnabled
    lockButton.Visible = active
    if active and not wasDriving then
        setCameraLock(false)
    elseif not active and wasDriving then
        setCameraLock(false)
        resetStick()
    end
    if not active then publishStick() end
    wasDriving = active
end)

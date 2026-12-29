-- Mobile-first single-stick vehicle controls with optional camera-heading lock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local defaultControls
local controlsDisabled = false

-- Roblox CoreGui mobile movement controls are not part of MadWheel driving.
-- Disable them only while the player is mounted; the custom joystick remains active.
task.spawn(function()
    local playerScripts = player:WaitForChild("PlayerScripts")
    local playerModule = playerScripts:WaitForChild("PlayerModule")
    local ok, module = pcall(require, playerModule)
    if ok and module and module.GetControls then
        defaultControls = module:GetControls()
    end
end)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("DriveVehicle")
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelVehicleControls"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 15
gui.Parent = player:WaitForChild("PlayerGui")

local activeTouch = nil
local stickVector = Vector2.zero
local cameraLock = false
local lastSend = 0
local sendInterval = 0.06
local DEADZONE = 0.12
local MAX_RADIUS = 54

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

local center = Instance.new("Frame")
center.Name = "StickKnob"
center.AnchorPoint = Vector2.new(0.5, 0.5)
center.Position = UDim2.fromScale(0.5, 0.5)
center.Size = UDim2.fromOffset(66, 66)
center.BackgroundColor3 = Color3.fromRGB(0, 185, 210)
center.BackgroundTransparency = 0.05
center.BorderSizePixel = 0
center.Parent = base
Instance.new("UICorner", center).CornerRadius = UDim.new(1, 0)
local centerStroke = Instance.new("UIStroke")
centerStroke.Color = Color3.fromRGB(220, 250, 255)
centerStroke.Thickness = 2
centerStroke.Transparency = 0.2
centerStroke.Parent = center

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
lockButton.AnchorPoint = Vector2.new(1, 1)
lockButton.Position = UDim2.new(1, -18, 1, -164)
lockButton.Size = UDim2.fromOffset(124, 48)
lockButton.BackgroundColor3 = Color3.fromRGB(28, 38, 53)
lockButton.BackgroundTransparency = 0.08
lockButton.BorderSizePixel = 0
lockButton.TextColor3 = Color3.fromRGB(240, 245, 250)
lockButton.TextSize = 14
lockButton.Font = Enum.Font.GothamBold
lockButton.Text = "CAM LOCK  OFF"
lockButton.Visible = false
lockButton.Parent = gui
Instance.new("UICorner", lockButton).CornerRadius = UDim.new(0, 12)
local lockStroke = Instance.new("UIStroke")
lockStroke.Color = Color3.fromRGB(110, 135, 160)
lockStroke.Transparency = 0.35
lockStroke.Parent = lockButton

local function setStick(screenPosition)
    local centerPosition = base.AbsolutePosition + base.AbsoluteSize / 2
    local delta = Vector2.new(screenPosition.X, screenPosition.Y) - centerPosition
    local clamped = delta.Magnitude > MAX_RADIUS and delta.Unit * MAX_RADIUS or delta
    stickVector = Vector2.new(clamped.X / MAX_RADIUS, -clamped.Y / MAX_RADIUS)
    center.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
end

local function resetStick()
    activeTouch = nil
    stickVector = Vector2.zero
    center.Position = UDim2.fromScale(0.5, 0.5)
end

base.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        if activeTouch == nil then
            activeTouch = input
            setStick(input.Position)
        end
    end
end)

UserInputService.TouchMoved:Connect(function(input)
    if activeTouch and input == activeTouch then
        setStick(input.Position)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if activeTouch and activeTouch.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement then
        setStick(input.Position)
    end
end)

UserInputService.TouchEnded:Connect(function(input)
    if activeTouch and input == activeTouch then resetStick() end
end)
UserInputService.InputEnded:Connect(function(input)
    if activeTouch and activeTouch.UserInputType == Enum.UserInputType.MouseButton1
        and input == activeTouch then resetStick() end
end)

lockButton.Activated:Connect(function()
    cameraLock = not cameraLock
    lockButton.Text = cameraLock and "CAM LOCK  ON" or "CAM LOCK  OFF"
    lockButton.BackgroundColor3 = cameraLock and Color3.fromRGB(0, 125, 150) or Color3.fromRGB(28, 38, 53)
end)

local keys = {
    [Enum.KeyCode.W] = "forward", [Enum.KeyCode.Up] = "forward",
    [Enum.KeyCode.S] = "back", [Enum.KeyCode.Down] = "back",
    [Enum.KeyCode.A] = "left", [Enum.KeyCode.Left] = "left",
    [Enum.KeyCode.D] = "right", [Enum.KeyCode.Right] = "right",
}
local held = {}
UserInputService.InputBegan:Connect(function(input, processed)
    if not processed and keys[input.KeyCode] then held[keys[input.KeyCode]] = true end
end)
UserInputService.InputEnded:Connect(function(input)
    if keys[input.KeyCode] then held[keys[input.KeyCode]] = false end
end)

local function isDriving()
    return player:GetAttribute("InLobby") ~= true
        and player:GetAttribute("VehicleDestroyed") ~= true
        and (player:GetAttribute("DriverHP") or 100) > 0
end

RunService.RenderStepped:Connect(function()
    local active = isDriving()
    if defaultControls and controlsDisabled ~= active then
        controlsDisabled = active
        if active then defaultControls:Disable() else defaultControls:Enable() end
    end
    base.Visible = active and UserInputService.TouchEnabled
    lockButton.Visible = active
    if not active then
        resetStick()
        table.clear(held)
        if lastSend ~= 0 then
            remote:FireServer(0, 0, 0, 0, cameraLock)
            lastSend = 0
        end
        return
    end

    local x, y = stickVector.X, stickVector.Y
    if not UserInputService.TouchEnabled then
        x = (held.right and 1 or 0) - (held.left and 1 or 0)
        y = (held.forward and 1 or 0) - (held.back and 1 or 0)
    end
    if math.abs(x) < DEADZONE then x = 0 end
    if math.abs(y) < DEADZONE then y = 0 end

    local throttle = math.clamp(y, -1, 1)
    local steer = cameraLock and 0 or math.clamp(x, -1, 1)
    local cameraYaw = 0
    local camera = Workspace.CurrentCamera
    if camera then
        local look = camera.CFrame.LookVector
        cameraYaw = math.atan2(-look.X, -look.Z)
    end

    local now = os.clock()
    if now - lastSend >= sendInterval then
        remote:FireServer(throttle, steer, 0, cameraYaw, cameraLock)
        lastSend = now
    end
end)

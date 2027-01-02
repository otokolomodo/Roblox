-- Invisible dynamic touch steering for mounted MadWheel drivers.
-- The first touch on the left side becomes the invisible touch-zone origin.
-- No joystick base, knob, labels, or other movement art is rendered.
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
local touchOrigin = nil
local stickVector = Vector2.zero
local cameraLock = false
local touchControlsDisabled = false
local MAX_RADIUS = 76
local DEADZONE = 0.12
local wasDriving = false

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

local function inLeftControlArea(position)
    local camera = workspace.CurrentCamera
    if not camera then return false end
    local viewport = camera.ViewportSize
    return position.X >= 0 and position.X <= viewport.X * 0.55
        and position.Y >= viewport.Y * 0.18 and position.Y <= viewport.Y * 0.94
end

local function beginTouch(input)
    if activeTouch or not inLeftControlArea(Vector2.new(input.Position.X, input.Position.Y)) then
        return
    end
    activeTouch = input
    touchOrigin = Vector2.new(input.Position.X, input.Position.Y)
    stickVector = Vector2.zero
    publishStick()
end

local function updateTouch(input)
    if input ~= activeTouch or not touchOrigin then return end
    local position = Vector2.new(input.Position.X, input.Position.Y)
    local delta = position - touchOrigin
    if delta.Magnitude > MAX_RADIUS then
        delta = delta.Unit * MAX_RADIUS
    end
    stickVector = Vector2.new(delta.X / MAX_RADIUS, -delta.Y / MAX_RADIUS)
    publishStick()
end

local function endTouch(input)
    if input == activeTouch then
        activeTouch = nil
        touchOrigin = nil
        stickVector = Vector2.zero
        publishStick()
    end
end

UserInputService.TouchStarted:Connect(beginTouch)
UserInputService.TouchMoved:Connect(updateTouch)
UserInputService.TouchEnded:Connect(endTouch)

lockButton.Activated:Connect(function()
    setCameraLock(not cameraLock)
end)

local function isDriving()
    if player:GetAttribute("InLobby") == true
        or player:GetAttribute("VehicleDestroyed") == true
        or (player:GetAttribute("DriverHP") or 100) <= 0 then
        return false
    end

    -- Match state alone is not proof that the local player is driving.
    -- Requiring the actual DriveSeat occupant prevents this script from
    -- disabling Roblox's on-foot mobile controls during spawn/release frames.
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local seat = humanoid and humanoid.SeatPart
    return seat ~= nil
        and seat:IsA("VehicleSeat")
        and seat.Name == "DriveSeat"
        and seat.Occupant == humanoid
end

RunService.RenderStepped:Connect(function()
    local active = isDriving()
    if UserInputService.TouchEnabled and touchControlsDisabled ~= active then
        touchControlsDisabled = active
        -- Disable Roblox's fixed visible thumbstick; raw touch drives our dynamic zone.
        GuiService.TouchControlsEnabled = not active
    end
    lockButton.Visible = active and UserInputService.TouchEnabled
    if active and not wasDriving then
        setCameraLock(false)
    elseif not active and wasDriving then
        setCameraLock(false)
        activeTouch = nil
        touchOrigin = nil
        stickVector = Vector2.zero
        publishStick()
    end
    if not active then publishStick() end
    wasDriving = active
end)

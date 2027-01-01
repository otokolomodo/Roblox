-- Invisible left-side touch zone for physical on-foot ragdoll movement.
-- Touch and hold anywhere in the left control area, then drag to steer.
-- No visible thumbstick is rendered; the touch origin acts as a virtual center.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local inputEvent = ReplicatedStorage:WaitForChild("MadWheelRagdollInput")
local SEND_INTERVAL = 0.033
local INPUT_DEADZONE = 0.035
local TOUCH_RADIUS = 76
local elapsed = 0
local activeTouch = nil
local touchOrigin = nil
local touchVector = Vector2.zero
local keysDown = {}

-- Disable the complete stock TouchGui so Roblox cannot leave a visible
-- thumbstick/DRIVE action on screen. Movement still uses raw invisible touch;
-- jump is rendered by our own small button below.
local function hideStockTouchGui()
    local touchGui = playerGui:FindFirstChild("TouchGui")
    if touchGui then
        touchGui.Enabled = false
    end
end
hideStockTouchGui()
playerGui.ChildAdded:Connect(function(child)
    if child.Name == "TouchGui" then
        child.Enabled = false
    end
end)

local jumpGui = Instance.new("ScreenGui")
jumpGui.Name = "MadWheelTouchControls"
jumpGui.ResetOnSpawn = false
jumpGui.DisplayOrder = 20
jumpGui.IgnoreGuiInset = true
jumpGui.Parent = playerGui

local jumpButton = Instance.new("TextButton")
jumpButton.Name = "JumpButton"
jumpButton.AnchorPoint = Vector2.new(1, 1)
jumpButton.Position = UDim2.new(1, -28, 1, -112)
jumpButton.Size = UDim2.fromOffset(72, 72)
jumpButton.BackgroundColor3 = Color3.fromRGB(28, 34, 43)
jumpButton.BackgroundTransparency = 0.18
jumpButton.BorderSizePixel = 0
jumpButton.Text = "JUMP"
jumpButton.TextColor3 = Color3.fromRGB(245, 248, 252)
jumpButton.TextSize = 14
jumpButton.Font = Enum.Font.GothamBold
jumpButton.AutoButtonColor = true
jumpButton.Parent = jumpGui

-- Consume touches on the left movement half before Roblox's default camera
-- controller sees them. The right half remains available for camera dragging.
local movementTouchShield = Instance.new("TextButton")
movementTouchShield.Name = "MovementTouchShield"
movementTouchShield.AnchorPoint = Vector2.zero
movementTouchShield.Position = UDim2.new(0, 0, 0, 0)
movementTouchShield.Size = UDim2.new(0.55, 0, 1, 0)
movementTouchShield.BackgroundTransparency = 1
movementTouchShield.BorderSizePixel = 0
movementTouchShield.Text = ""
movementTouchShield.AutoButtonColor = false
movementTouchShield.Active = true
movementTouchShield.Selectable = false
movementTouchShield.ZIndex = 1
movementTouchShield.Parent = jumpGui
local jumpCorner = Instance.new("UICorner")
jumpCorner.CornerRadius = UDim.new(1, 0)
jumpCorner.Parent = jumpButton
local jumpStroke = Instance.new("UIStroke")
jumpStroke.Color = Color3.fromRGB(145, 165, 185)
jumpStroke.Transparency = 0.35
jumpStroke.Thickness = 1.5
jumpStroke.Parent = jumpButton

local function configureCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then animate.Disabled = true end
    local camera = Workspace.CurrentCamera
    if camera then
        -- Follow the stable root/controller proxy, not the floppy torso.
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = character:FindFirstChild("HumanoidRootPart") or humanoid
    end
end

player.CharacterAdded:Connect(configureCharacter)
if player.Character then task.spawn(configureCharacter, player.Character) end

local function inLeftControlArea(position)
    local camera = Workspace.CurrentCamera
    if not camera then return false end
    local viewport = camera.ViewportSize
    -- Invisible rectangular zone: left 55% of screen, excluding top status area.
    return position.X >= 0 and position.X <= viewport.X * 0.55
        and position.Y >= viewport.Y * 0.18 and position.Y <= viewport.Y * 0.94
end

local function beginTouch(input)
    if activeTouch or not inLeftControlArea(Vector2.new(input.Position.X, input.Position.Y)) then
        return
    end
    activeTouch = input
    touchOrigin = Vector2.new(input.Position.X, input.Position.Y)
    touchVector = Vector2.zero
end

local function updateTouch(input)
    if input ~= activeTouch or not touchOrigin then return end
    local position = Vector2.new(input.Position.X, input.Position.Y)
    local delta = position - touchOrigin
    if delta.Magnitude > TOUCH_RADIUS then
        delta = delta.Unit * TOUCH_RADIUS
    end
    touchVector = Vector2.new(delta.X / TOUCH_RADIUS, delta.Y / TOUCH_RADIUS)
end

local function endTouch(input)
    if input == activeTouch then
        activeTouch = nil
        touchOrigin = nil
        touchVector = Vector2.zero
    end
end

UserInputService.TouchStarted:Connect(beginTouch)
UserInputService.TouchMoved:Connect(updateTouch)
UserInputService.TouchEnded:Connect(endTouch)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType == Enum.UserInputType.Keyboard then
        keysDown[input.KeyCode] = true
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Keyboard then
        keysDown[input.KeyCode] = nil
    end
end)

local function getLocalMoveVector()
    if activeTouch then
        -- Screen Y grows downward; invert it to obtain forward/back movement.
        return Vector3.new(touchVector.X, 0, touchVector.Y)
    end
    local function pressed(first, second)
        return (keysDown[first] and 1 or 0) + (keysDown[second] and 1 or 0) > 0
    end
    local x = (pressed(Enum.KeyCode.D, Enum.KeyCode.Right) and 1 or 0)
        - (pressed(Enum.KeyCode.A, Enum.KeyCode.Left) and 1 or 0)
    local z = (pressed(Enum.KeyCode.S, Enum.KeyCode.Down) and 1 or 0)
        - (pressed(Enum.KeyCode.W, Enum.KeyCode.Up) and 1 or 0)
    local direction = Vector3.new(x, 0, z)
    return direction.Magnitude > 1 and direction.Unit or direction
end

local function getWorldMoveVector()
    local move = getLocalMoveVector()
    -- The stick directly selects a world-space facing direction. Camera yaw
    -- must not turn forward input into a sideways/backward gait command.
    local direction = Vector3.new(move.X, 0, move.Z)
    if direction.Magnitude < INPUT_DEADZONE then return Vector3.zero end
    return direction.Magnitude > 1 and direction.Unit or direction
end
RunService.RenderStepped:Connect(function(dt)
    local character = player.Character
    if character and character:GetAttribute("MadWheelRagdollMode") == "active" then
        local controller = character:FindFirstChild("MW_HalfSwordPelvisController")
        local camera = Workspace.CurrentCamera
        if controller and camera and camera.CameraSubject ~= controller then
            camera.CameraType = Enum.CameraType.Custom
            camera.CameraSubject = controller
        end
    end
    elapsed += dt
    if elapsed < SEND_INTERVAL then return end
    elapsed = 0
    local character = player.Character
    if character and character:GetAttribute("MadWheelRagdoll") then
        inputEvent:FireServer("move", getWorldMoveVector())
        local camera = Workspace.CurrentCamera
        if camera then
            local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
            if look.Magnitude > 0.01 then inputEvent:FireServer("look", look.Unit) end
        end
    end
end)

local function onJumpAction(_, inputState)
    if inputState == Enum.UserInputState.Begin then
        local character = player.Character
        if character and character:GetAttribute("MadWheelRagdoll") then
            inputEvent:FireServer("jump")
        end
    end
    return Enum.ContextActionResult.Sink
end

local function requestJump()
    local character = player.Character
    if character and character:GetAttribute("MadWheelRagdoll") then
        inputEvent:FireServer("jump")
    end
end

jumpButton.Activated:Connect(requestJump)
ContextActionService:BindAction("MadWheelJump", function(_, inputState)
    if inputState == Enum.UserInputState.Begin then requestJump() end
    return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Space)

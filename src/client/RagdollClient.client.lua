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
local SEND_INTERVAL = 0.06
local TOUCH_RADIUS = 76
local elapsed = 0
local activeTouch = nil
local touchOrigin = nil
local touchVector = Vector2.zero
local keysDown = {}

-- The stock Roblox thumbstick is intentionally hidden. Movement is read from
-- raw touch input below, so it does not depend on Humanoid/PlayerModule state.
local function hideDefaultTouchControls()
    local function hideThumbstick(object)
        if object:IsA("GuiObject")
            and (object.Name == "DynamicThumbstickFrame"
                or object.Name == "ThumbstickFrame"
                or object.Name == "Thumbstick") then
            object.Visible = false
        end
    end

    local touchGui = playerGui:FindFirstChild("TouchGui")
    if touchGui then
        for _, object in ipairs(touchGui:GetDescendants()) do
            hideThumbstick(object)
        end
        touchGui.DescendantAdded:Connect(hideThumbstick)
    end
end
hideDefaultTouchControls()
playerGui.ChildAdded:Connect(function(child)
    if child.Name == "TouchGui" then
        task.defer(hideDefaultTouchControls)
    end
end)

local function configureCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then animate.Disabled = true end
    local camera = Workspace.CurrentCamera
    if camera then
        local bodySubject = character:FindFirstChild("UpperTorso")
            or character:FindFirstChild("Torso")
            or character:FindFirstChild("Head")
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = bodySubject or humanoid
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
    local camera = Workspace.CurrentCamera
    if not camera then return Vector3.zero end
    local forward = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
    local right = Vector3.new(camera.CFrame.RightVector.X, 0, camera.CFrame.RightVector.Z)
    if forward.Magnitude < 0.001 or right.Magnitude < 0.001 then
        return Vector3.zero
    end
    forward = forward.Unit
    right = right.Unit
    local direction = right * move.X - forward * move.Z
    return direction.Magnitude > 1 and direction.Unit or direction
end

RunService.RenderStepped:Connect(function(dt)
    elapsed += dt
    if elapsed < SEND_INTERVAL then return end
    elapsed = 0
    local character = player.Character
    if character and character:GetAttribute("MadWheelRagdoll") then
        inputEvent:FireServer("move", getWorldMoveVector())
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

ContextActionService:BindAction("MadWheelJump", onJumpAction, true, Enum.KeyCode.Space)
ContextActionService:SetTitle("MadWheelJump", "JUMP")
ContextActionService:SetPosition("MadWheelJump", UDim2.new(1, -105, 1, -175))

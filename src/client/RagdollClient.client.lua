-- Visible left-side virtual joystick for physical on-foot ragdoll movement.
-- The right side of the screen remains dedicated to camera dragging.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Lighting = game:GetService("Lighting")
local deathActionEvent = ReplicatedStorage:WaitForChild("MadWheelDeathAction")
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

-- Visible fixed-base joystick. Its knob follows the active finger while the
-- server receives the same normalized movement vector used by keyboard input.
local joystickBase = Instance.new("Frame")
joystickBase.Name = "MovementJoystick"
joystickBase.AnchorPoint = Vector2.new(0, 1)
joystickBase.Position = UDim2.new(0, 28, 1, -148)
joystickBase.Size = UDim2.fromOffset(136, 136)
joystickBase.BackgroundColor3 = Color3.fromRGB(18, 23, 31)
joystickBase.BackgroundTransparency = 0.28
joystickBase.BorderSizePixel = 0
joystickBase.Visible = true
joystickBase.Active = true
joystickBase.ZIndex = 3
joystickBase.Parent = jumpGui
local joystickBaseCorner = Instance.new("UICorner")
joystickBaseCorner.CornerRadius = UDim.new(1, 0)
joystickBaseCorner.Parent = joystickBase
local joystickBaseStroke = Instance.new("UIStroke")
joystickBaseStroke.Color = Color3.fromRGB(220, 230, 240)
joystickBaseStroke.Transparency = 0.28
joystickBaseStroke.Thickness = 2
joystickBaseStroke.Parent = joystickBase

local joystickKnob = Instance.new("Frame")
joystickKnob.Name = "StickKnob"
joystickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
joystickKnob.Position = UDim2.fromScale(0.5, 0.5)
joystickKnob.Size = UDim2.fromOffset(58, 58)
joystickKnob.BackgroundColor3 = Color3.fromRGB(190, 205, 220)
joystickKnob.BackgroundTransparency = 0.08
joystickKnob.BorderSizePixel = 0
joystickKnob.ZIndex = 4
joystickKnob.Parent = joystickBase
local joystickKnobCorner = Instance.new("UICorner")
joystickKnobCorner.CornerRadius = UDim.new(1, 0)
joystickKnobCorner.Parent = joystickKnob
local joystickKnobStroke = Instance.new("UIStroke")
joystickKnobStroke.Color = Color3.fromRGB(255, 255, 255)
joystickKnobStroke.Transparency = 0.2
joystickKnobStroke.Thickness = 1.5
joystickKnobStroke.Parent = joystickKnob

local jumpCorner = Instance.new("UICorner")
jumpCorner.CornerRadius = UDim.new(1, 0)
jumpCorner.Parent = jumpButton
local jumpStroke = Instance.new("UIStroke")
jumpStroke.Color = Color3.fromRGB(145, 165, 185)
jumpStroke.Transparency = 0.35
jumpStroke.Thickness = 1.5
jumpStroke.Parent = jumpButton

local hideDeathScreen

local function configureCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then animate.Disabled = true end
    hideDeathScreen()
    local camera = Workspace.CurrentCamera
    if camera then
        -- Follow the stable root/controller proxy, not the floppy torso.
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = humanoid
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
    if activeTouch then return end
    local touchPoint = Vector2.new(input.Position.X, input.Position.Y)
    if not inLeftControlArea(touchPoint) then return end
    local center = joystickBase.AbsolutePosition + joystickBase.AbsoluteSize * 0.5
    if (touchPoint - center).Magnitude > 94 then return end
    activeTouch = input
    touchOrigin = joystickBase.AbsolutePosition + joystickBase.AbsoluteSize * 0.5
    touchVector = Vector2.zero
    joystickKnob.Position = UDim2.fromScale(0.5, 0.5)
end

local function updateTouch(input)
    if input ~= activeTouch or not touchOrigin then return end
    local position = Vector2.new(input.Position.X, input.Position.Y)
    local delta = position - touchOrigin
    if delta.Magnitude > TOUCH_RADIUS then
        delta = delta.Unit * TOUCH_RADIUS
    end
    touchVector = Vector2.new(delta.X / TOUCH_RADIUS, delta.Y / TOUCH_RADIUS)
    joystickKnob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
end

local function endTouch(input)
    if input == activeTouch then
        activeTouch = nil
        touchOrigin = nil
        touchVector = Vector2.zero
        joystickKnob.Position = UDim2.fromScale(0.5, 0.5)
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


-- Death flow: monochrome overlay, explicit Respawn/Lobby choices, and a
-- ten-second automatic respawn. A generation token prevents duplicate actions.
local DEATH_COUNTDOWN_SECONDS = 10
local deathGeneration = 0
local deathChoiceMade = false
local deathGui = Instance.new("ScreenGui")
deathGui.Name = "MadWheelDeathScreen"
deathGui.ResetOnSpawn = false
deathGui.DisplayOrder = 100
deathGui.IgnoreGuiInset = true
deathGui.Enabled = false
deathGui.Parent = playerGui

local deathFilter = Instance.new("ColorCorrectionEffect")
deathFilter.Name = "MadWheelDeathMonochrome"
deathFilter.Saturation = -1
deathFilter.Contrast = 0.12
deathFilter.Brightness = -0.08
deathFilter.Enabled = false
deathFilter.Parent = Lighting

local deathShade = Instance.new("Frame")
deathShade.Name = "DeathShade"
deathShade.Size = UDim2.fromScale(1, 1)
deathShade.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
deathShade.BackgroundTransparency = 0.18
deathShade.BorderSizePixel = 0
deathShade.Active = true
deathShade.Parent = deathGui

local deathPanel = Instance.new("Frame")
deathPanel.Name = "DeathPanel"
deathPanel.AnchorPoint = Vector2.new(0.5, 0.5)
deathPanel.Position = UDim2.fromScale(0.5, 0.5)
deathPanel.Size = UDim2.new(0.82, 0, 0, 250)
deathPanel.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
deathPanel.BorderSizePixel = 0
deathPanel.Parent = deathShade
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 14)
panelCorner.Parent = deathPanel
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(115, 115, 115)
panelStroke.Transparency = 0.35
panelStroke.Parent = deathPanel

local deathTitle = Instance.new("TextLabel")
deathTitle.BackgroundTransparency = 1
deathTitle.Position = UDim2.new(0, 12, 0, 14)
deathTitle.Size = UDim2.new(1, -24, 0, 42)
deathTitle.Font = Enum.Font.GothamBlack
deathTitle.Text = "YOU DIED"
deathTitle.TextColor3 = Color3.fromRGB(245, 245, 245)
deathTitle.TextSize = 28
deathTitle.Parent = deathPanel

local countdownLabel = Instance.new("TextLabel")
countdownLabel.BackgroundTransparency = 1
countdownLabel.Position = UDim2.new(0, 12, 0, 58)
countdownLabel.Size = UDim2.new(1, -24, 0, 32)
countdownLabel.Font = Enum.Font.GothamMedium
countdownLabel.Text = "Respawning in 10..."
countdownLabel.TextColor3 = Color3.fromRGB(190, 190, 190)
countdownLabel.TextSize = 16
countdownLabel.Parent = deathPanel

local function makeDeathButton(name, label, position, color)
    local button = Instance.new("TextButton")
    button.Name = name
    button.AnchorPoint = Vector2.new(0.5, 0)
    button.Position = position
    button.Size = UDim2.new(0.78, 0, 0, 54)
    button.BackgroundColor3 = color
    button.BorderSizePixel = 0
    button.AutoButtonColor = true
    button.Font = Enum.Font.GothamBold
    button.Text = label
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.TextSize = 17
    button.Modal = true
    button.Parent = deathPanel
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 9)
    corner.Parent = button
    return button
end

local respawnButton = makeDeathButton(
    "RespawnButton", "RESPAWN", UDim2.new(0.5, 0, 0, 104), Color3.fromRGB(230, 230, 230))
respawnButton.TextColor3 = Color3.fromRGB(20, 20, 20)
local lobbyButton = makeDeathButton(
    "LobbyButton", "LOBBY", UDim2.new(0.5, 0, 0, 170), Color3.fromRGB(65, 65, 65))

hideDeathScreen = function()
    deathGeneration += 1
    deathChoiceMade = false
    if deathGui then deathGui.Enabled = false end
    if deathFilter then deathFilter.Enabled = false end
end

local function chooseDeathAction(action)
    if deathChoiceMade then return end
    deathChoiceMade = true
    deathGeneration += 1
    countdownLabel.Text = action == "lobby" and "Returning to lobby..." or "Respawning..."
    respawnButton.Active = false
    lobbyButton.Active = false
    deathActionEvent:FireServer(action)
end

respawnButton.Activated:Connect(function() chooseDeathAction("respawn") end)
lobbyButton.Activated:Connect(function() chooseDeathAction("lobby") end)

local function showDeathScreen()
    if deathGui.Enabled then return end
    deathGeneration += 1
    local generation = deathGeneration
    deathChoiceMade = false
    respawnButton.Active = true
    lobbyButton.Active = true
    deathGui.Enabled = true
    deathFilter.Enabled = true
    task.spawn(function()
        for remaining = DEATH_COUNTDOWN_SECONDS, 0, -1 do
            if generation ~= deathGeneration or deathChoiceMade or not deathGui.Enabled then
                return
            end
            countdownLabel.Text = "Respawning in " .. tostring(remaining) .. "..."
            if remaining == 0 then
                chooseDeathAction("respawn")
                return
            end
            task.wait(1)
        end
    end)
end

deathActionEvent.OnClientEvent:Connect(function(action)
    if action == "died" then showDeathScreen() end
end)

local function bindDeath(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid then humanoid.Died:Connect(showDeathScreen) end
end
player.CharacterAdded:Connect(bindDeath)
if player.Character then task.spawn(bindDeath, player.Character) end


-- Temporary QA control. Remove this button and its RemoteEvent action before
-- the public release; it deliberately has no combat/gameplay role.
local debugFloppyEnabled = false
local debugFloppyButton = Instance.new("TextButton")
debugFloppyButton.Name = "DebugFullFloppyButton"
debugFloppyButton.AnchorPoint = Vector2.new(0, 0)
debugFloppyButton.Position = UDim2.new(0, 14, 0, 54)
debugFloppyButton.Size = UDim2.fromOffset(190, 38)
debugFloppyButton.BackgroundColor3 = Color3.fromRGB(70, 45, 45)
debugFloppyButton.BorderSizePixel = 0
debugFloppyButton.Text = "DEBUG: FULL BODY FLOPPY"
debugFloppyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
debugFloppyButton.TextSize = 11
debugFloppyButton.Font = Enum.Font.GothamBold
debugFloppyButton.Parent = jumpGui
local debugCorner = Instance.new("UICorner")
debugCorner.CornerRadius = UDim.new(0, 7)
debugCorner.Parent = debugFloppyButton
debugFloppyButton.Activated:Connect(function()
    debugFloppyEnabled = not debugFloppyEnabled
    debugFloppyButton.BackgroundColor3 = debugFloppyEnabled
        and Color3.fromRGB(145, 65, 65) or Color3.fromRGB(70, 45, 45)
    inputEvent:FireServer("debugFloppy", debugFloppyEnabled)
end)

-- Skull-only camera response. Normal camera output remains untouched.
local skullWobbleClock = 0
RunService.RenderStepped:Connect(function(dt)
    local character = player.Character
    if not character or character:GetAttribute("SkullFractured") ~= true then
        skullWobbleClock = 0
        return
    end
    skullWobbleClock += dt
    local camera = Workspace.CurrentCamera
    if not camera then return end
    local amount = math.rad(0.22)
    local roll = math.sin(skullWobbleClock * 2.7) * amount
    local pitch = math.sin(skullWobbleClock * 1.9) * amount * 0.45
    camera.CFrame = camera.CFrame * CFrame.Angles(pitch, 0, roll)
end)

-- Invisible left-side touch zone for physical on-foot ragdoll movement.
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

-- Hide Roblox's stock touch controls. Movement uses a dynamic invisible
-- left-side touch zone; the touch origin follows the player's first touch.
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

local hideDeathScreen

local cameraAnchor = nil
local cameraFollowConnection = nil

local function clearCameraAnchor(fallbackSubject)
    if cameraFollowConnection then
        cameraFollowConnection:Disconnect()
        cameraFollowConnection = nil
    end
    if cameraAnchor then
        if Workspace.CurrentCamera and Workspace.CurrentCamera.CameraSubject == cameraAnchor then
            Workspace.CurrentCamera.CameraSubject = fallbackSubject
        end
        cameraAnchor:Destroy()
        cameraAnchor = nil
    end
end

local function createUprightCameraAnchor(character, humanoid)
    clearCameraAnchor(humanoid)
    local anchor = Instance.new("Part")
    anchor.Name = "MadWheelCameraAnchor"
    anchor.Size = Vector3.new(0.2, 0.2, 0.2)
    anchor.Transparency = 1
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanTouch = false
    anchor.CanQuery = false
    anchor.CastShadow = false
    anchor.CFrame = CFrame.new(character:GetPivot().Position)
    anchor.Parent = Workspace
    cameraAnchor = anchor
    cameraFollowConnection = RunService.RenderStepped:Connect(function()
        if not character.Parent or not anchor.Parent then
            clearCameraAnchor(humanoid)
            return
        end
        local focus = character:FindFirstChild("LowerTorso")
            or character:FindFirstChild("Torso")
            or character:FindFirstChild("HumanoidRootPart")
        if focus and focus:IsA("BasePart") then
            -- Position follows the ragdoll, but identity rotation keeps the
            -- default camera horizon stable when the body tumbles or falls.
            anchor.CFrame = CFrame.new(focus.Position)
        end
    end)
    return anchor
end

local function configureCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then animate.Disabled = true end
    hideDeathScreen()

    local function refreshCameraSubject()
        local camera = Workspace.CurrentCamera
        if not camera then return end
        camera.CameraType = Enum.CameraType.Custom
        local mode = character:GetAttribute("MadWheelRagdollMode")
        if mode == "passive" then
            clearCameraAnchor(humanoid)
            local vehicle = Workspace:FindFirstChild("MadWheelVehicle_" .. player.UserId)
            local seat = vehicle and vehicle:FindFirstChild("DriveSeat")
            if seat and seat:IsA("VehicleSeat") then
                -- Track the actual vehicle chassis while mounted. The Humanoid
                -- camera can lag behind a seat-welded passive ragdoll.
                camera.CameraSubject = seat
                return
            end
        elseif mode == "active" then
            camera.CameraSubject = createUprightCameraAnchor(character, humanoid)
            return
        end
        clearCameraAnchor(humanoid)
        camera.CameraSubject = humanoid
    end

    refreshCameraSubject()
    character:GetAttributeChangedSignal("MadWheelRagdollMode"):Connect(refreshCameraSubject)
    character:GetAttributeChangedSignal("MadWheelSpawnReady"):Connect(refreshCameraSubject)
    humanoid:GetPropertyChangedSignal("SeatPart"):Connect(refreshCameraSubject)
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
    -- Dynamic invisible joystick: wherever the player first touches within
    -- the left movement zone becomes the temporary stick origin.
    activeTouch = input
    touchOrigin = touchPoint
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
    local mode = character and character:GetAttribute("MadWheelRagdollMode")
    local onFoot = character ~= nil
        and character:GetAttribute("MadWheelRagdoll") == true
        and mode == "active"
    -- Mounted drivers get vehicle steering only. Do not display or capture the
    -- on-foot movement/jump controls while the passenger is attached to a car.
    jumpButton.Visible = onFoot
    movementTouchShield.Visible = onFoot
    movementTouchShield.Active = onFoot
    if not onFoot then
        activeTouch = nil
        touchOrigin = nil
        touchVector = Vector2.zero
    end
    elapsed += dt
    if elapsed < SEND_INTERVAL then return end
    elapsed = 0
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
debugFloppyButton.Visible = false -- debug-only control; never expose it in the player HUD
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

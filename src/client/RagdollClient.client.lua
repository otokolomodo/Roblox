-- Read Roblox's actual mobile thumbstick / keyboard / gamepad controls.
-- Humanoid.MoveDirection is not reliable after disabling the Humanoid state machine,
-- so convert PlayerModule's move vector into camera-relative world movement ourselves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerScripts = player:WaitForChild("PlayerScripts")
local playerModule = require(playerScripts:WaitForChild("PlayerModule"))
local controls = playerModule:GetControls()
local inputEvent = ReplicatedStorage:WaitForChild("MadWheelRagdollInput")
local sendInterval = 0.08
local elapsed = 0

local function configureCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then animate.Disabled = true end
    local camera = Workspace.CurrentCamera
    if camera then
        local bodySubject = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("Head")
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = bodySubject or humanoid
    end
end

player.CharacterAdded:Connect(configureCharacter)
if player.Character then task.spawn(configureCharacter, player.Character) end

local function getWorldMoveVector()
    local move = controls:GetMoveVector()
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
    if elapsed < sendInterval then return end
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

-- Humanoid jump is disabled because the Humanoid state machine is off.
-- Bind our own touch button so mobile players still have a reliable jump input.
ContextActionService:BindAction("MadWheelJump", onJumpAction, true, Enum.KeyCode.Space)
ContextActionService:SetTitle("MadWheelJump", "JUMP")
ContextActionService:SetPosition("MadWheelJump", UDim2.new(1, -105, 1, -175))

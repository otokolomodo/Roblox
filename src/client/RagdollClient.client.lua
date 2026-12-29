-- Reuse Roblox's mobile thumbstick and keyboard/gamepad movement vector,
-- then drive the server-simulated ragdoll with physical forces.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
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
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = humanoid
    end
end

player.CharacterAdded:Connect(configureCharacter)
if player.Character then task.spawn(configureCharacter, player.Character) end

RunService.RenderStepped:Connect(function(dt)
    elapsed += dt
    if elapsed < sendInterval then return end
    elapsed = 0
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid and character:GetAttribute("MadWheelRagdoll") then
        inputEvent:FireServer("move", humanoid.MoveDirection)
    end
end)

UserInputService.JumpRequest:Connect(function()
    local character = player.Character
    if character and character:GetAttribute("MadWheelRagdoll") then
        inputEvent:FireServer("jump")
    end
end)

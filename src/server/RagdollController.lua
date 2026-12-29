-- Persistent physical ragdoll. There is intentionally no GetUp/Recover path.
local RagdollController = {}

function RagdollController.EnableRagdoll(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid or character:GetAttribute("MadWheelRagdoll") then
        return
    end

    character:SetAttribute("MadWheelRagdoll", true)
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.AutoRotate = false
    humanoid.PlatformStand = true
    humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)

    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            local accessory = part:FindFirstAncestorOfClass("Accessory")
            if accessory then
                part.CanCollide = false
                part.CanTouch = false
                part.Massless = true
            else
                part.CanCollide = part.Name ~= "HumanoidRootPart"
            end
        end
    end

    for _, joint in ipairs(character:GetDescendants()) do
        if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
            local attachment0 = Instance.new("Attachment")
            attachment0.Name = "RagdollA0_" .. joint.Name
            attachment0.CFrame = joint.C0
            attachment0.Parent = joint.Part0

            local attachment1 = Instance.new("Attachment")
            attachment1.Name = "RagdollA1_" .. joint.Name
            attachment1.CFrame = joint.C1
            attachment1.Parent = joint.Part1

            local socket = Instance.new("BallSocketConstraint")
            socket.Name = "RagdollJoint_" .. joint.Name
            socket.Attachment0 = attachment0
            socket.Attachment1 = attachment1
            socket.LimitsEnabled = true
            socket.UpperAngle = 48
            socket.TwistLimitsEnabled = true
            socket.TwistLowerAngle = -35
            socket.TwistUpperAngle = 35
            socket.Parent = joint.Parent
            joint.Enabled = false
        end
    end

    humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

-- Called only after vehicle destruction. It deliberately preserves all ragdoll
-- constraints and keeps the Humanoid in Physics instead of restoring Motor6Ds.
function RagdollController.ReleaseFromVehicle(character)
    if not character or not character.Parent then return end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end

    character:SetAttribute("MadWheelRagdoll", true)
    humanoid.AutoRotate = false
    humanoid.PlatformStand = true
    humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
    humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

return RagdollController

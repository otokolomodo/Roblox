-- Converts the driver rig's Motor6D joints into physical ball-socket joints.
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
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = part.Name ~= "HumanoidRootPart"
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

function RagdollController.Recover(character)
    if not character or not character.Parent then return end
    for _, item in ipairs(character:GetDescendants()) do
        if item:IsA("BallSocketConstraint") and item.Name:match("^RagdollJoint_") then
            item:Destroy()
        elseif item:IsA("Attachment") and (item.Name:match("^RagdollA0_") or item.Name:match("^RagdollA1_")) then
            item:Destroy()
        elseif item:IsA("Motor6D") then
            item.Enabled = true
        end
    end

    character:SetAttribute("MadWheelRagdoll", false)
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
            if part.Name == "HumanoidRootPart" then part.Massless = false end
        end
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health > 0 then
        humanoid.PlatformStand = false
        humanoid.AutoRotate = true
        humanoid.WalkSpeed = 8
        humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
end

return RagdollController

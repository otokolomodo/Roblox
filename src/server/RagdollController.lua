-- Persistent physical ragdoll for R6 and R15 avatars.
-- Motor6D joints are replaced by BallSocketConstraints; there is no get-up path.
local RagdollController = {}

local function normalizedJointName(name)
    return (name:gsub("%s+", ""))
end

local function limitsForJoint(name)
    name = normalizedJointName(name)
    if name == "Neck" then
        return 55, -55, 55
    elseif name == "Waist" or name == "Root" or name == "RootJoint" then
        return 65, -60, 60
    elseif name == "LeftShoulder" or name == "RightShoulder"
        or name == "LeftHip" or name == "RightHip" then
        return 105, -85, 85
    elseif name == "LeftElbow" or name == "RightElbow"
        or name == "LeftKnee" or name == "RightKnee" then
        return 125, -25, 25
    end
    return 100, -75, 75
end

function RagdollController.EnableRagdoll(character)
    if not character or not character.Parent or character:GetAttribute("MadWheelRagdoll") then
        return false
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then
        return false
    end

    character:SetAttribute("MadWheelRagdoll", true)
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.AutoRotate = false
    humanoid.PlatformStand = true
    humanoid.JumpPower = 0
    humanoid.JumpHeight = 0
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
    humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)

    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then
        animate.Disabled = true
    end

    for _, item in ipairs(character:GetDescendants()) do
        if item:IsA("BasePart") then
            local accessory = item:FindFirstAncestorOfClass("Accessory")
            if accessory then
                item.CanCollide = false
                item.CanTouch = false
                item.Massless = true
            else
                item.CanCollide = item.Name ~= "HumanoidRootPart"
                item.CanTouch = true
                item.Massless = item.Name == "HumanoidRootPart"
            end
        end
    end

    local converted = 0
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

            local noCollision = Instance.new("NoCollisionConstraint")
            noCollision.Name = "RagdollNoCollision_" .. joint.Name
            noCollision.Part0 = joint.Part0
            noCollision.Part1 = joint.Part1
            noCollision.Parent = joint.Parent

            local upperAngle, twistLower, twistUpper = limitsForJoint(joint.Name)
            local socket = Instance.new("BallSocketConstraint")
            socket.Name = "RagdollSocket_" .. joint.Name
            socket.Attachment0 = attachment0
            socket.Attachment1 = attachment1
            socket.LimitsEnabled = true
            socket.UpperAngle = upperAngle
            socket.TwistLimitsEnabled = true
            socket.TwistLowerAngle = twistLower
            socket.TwistUpperAngle = twistUpper
            socket.MaxFrictionTorque = 0
            socket.Restitution = 0
            socket.Parent = joint.Parent

            joint.Enabled = false
            converted += 1
        end
    end

    if converted == 0 then
        character:SetAttribute("MadWheelRagdoll", false)
        warn("[MadWheel] No Motor6D joints found; ragdoll conversion skipped for " .. character.Name)
        return false
    end

    humanoid:ChangeState(Enum.HumanoidStateType.Physics)
    return true
end

return RagdollController

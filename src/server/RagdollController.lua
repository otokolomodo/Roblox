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
    humanoid.JumpPower = 0
    humanoid.JumpHeight = 0
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
    humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
    -- Stop the default avatar animation controller from trying to pose joints.
    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then
        animate.Disabled = true
    end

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

    -- Fold the legs into a visible seated riding pose before converting joints
    -- to sockets. Apply proximal joints first and explicitly place Part1 so the
    -- pose is established before Motor6Ds are disabled.
    local poseOrder = {
        Waist = CFrame.Angles(math.rad(-10), 0, 0),
        LeftHip = CFrame.Angles(math.rad(78), 0, 0),
        RightHip = CFrame.Angles(math.rad(78), 0, 0),
        LeftKnee = CFrame.Angles(math.rad(-92), 0, 0),
        RightKnee = CFrame.Angles(math.rad(-92), 0, 0),
    }
    for _, jointName in ipairs({"Waist", "LeftHip", "RightHip", "LeftKnee", "RightKnee"}) do
        for _, joint in ipairs(character:GetDescendants()) do
            if joint:IsA("Motor6D") and joint.Part0 and joint.Part1
                and joint.Name:gsub("%s+", "") == jointName then
                joint.C0 = joint.C0 * poseOrder[jointName]
                joint.Transform = CFrame.identity
                joint.Part1.CFrame = joint.Part0.CFrame * joint.C0 * joint.C1:Inverse()
            end
        end
    end

    for _, joint in ipairs(character:GetDescendants()) do
        if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
            local jointName = joint.Name:gsub("%s+", "")
            if jointName == "LeftHip" or jointName == "RightHip" then
                joint.C0 = joint.C0 * CFrame.Angles(math.rad(78), 0, 0)
            elseif jointName == "LeftKnee" or jointName == "RightKnee" then
                joint.C0 = joint.C0 * CFrame.Angles(math.rad(-92), 0, 0)
            elseif jointName == "Waist" then
                joint.C0 = joint.C0 * CFrame.Angles(math.rad(-10), 0, 0)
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

            -- Keep adjacent body segments from colliding at the joint. Without
            -- this, loose limbs can snag each other and violently jitter.
            local noJointCollision = Instance.new("NoCollisionConstraint")
            noJointCollision.Name = "RagdollNoJointCollision_" .. joint.Name
            noJointCollision.Part0 = joint.Part0
            noJointCollision.Part1 = joint.Part1
            noJointCollision.Parent = joint.Parent

            local socket = Instance.new("BallSocketConstraint")
            socket.Name = "RagdollJoint_" .. joint.Name
            socket.Attachment0 = attachment0
            socket.Attachment1 = attachment1
            -- Use loose, joint-specific ranges so the body collapses naturally
            -- instead of behaving like a stiff Roblox avatar with short hinges.
            local jointName = joint.Name:gsub("%s+", "")
            socket.LimitsEnabled = true
            socket.TwistLimitsEnabled = true
            if jointName == "Neck" then
                socket.UpperAngle = 55
                socket.TwistLowerAngle = -55
                socket.TwistUpperAngle = 55
            elseif jointName == "Waist" or jointName == "Root" or jointName == "RootJoint" then
                socket.UpperAngle = 65
                socket.TwistLowerAngle = -60
                socket.TwistUpperAngle = 60
            elseif jointName == "LeftShoulder" or jointName == "RightShoulder"
                or jointName == "LeftHip" or jointName == "RightHip" then
                socket.UpperAngle = 100
                socket.TwistLowerAngle = -85
                socket.TwistUpperAngle = 85
            elseif jointName == "LeftElbow" or jointName == "RightElbow"
                or jointName == "LeftKnee" or jointName == "RightKnee" then
                socket.UpperAngle = 125
                socket.TwistLowerAngle = -20
                socket.TwistUpperAngle = 20
            else
                socket.UpperAngle = 100
                socket.TwistLowerAngle = -75
                socket.TwistUpperAngle = 75
            end
            socket.MaxFrictionTorque = 0
            socket.Restitution = 0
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

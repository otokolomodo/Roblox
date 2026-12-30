-- Physical ragdoll support for both legacy Motor6D rigs and Avatar Joint Upgrade rigs.
-- AJU avatars already contain BallSocketConstraints; their AnimationConstraints must be
-- switched from kinematic animation to force-free physical simulation.
local RunService = game:GetService("RunService")

local RagdollController = {}

local function addFootContactCollider(character, foot)
    if not foot or not foot:IsA("BasePart") then return false end

    -- A low-profile sphere supplements the thin R15 foot collision mesh.
    -- Its rounded profile avoids the sharp edges that made the old box proxies snag.
    local collider = Instance.new("Part")
    collider.Name = "MW_RagdollFootCollider"
    collider.Shape = Enum.PartType.Ball
    collider.Size = Vector3.new(1.05, 0.42, 1.05)
    collider.CFrame = foot.CFrame * CFrame.new(0, -0.12, 0)
    collider.Transparency = 1
    collider.Anchored = false
    collider.CanCollide = true
    collider.CanTouch = false
    collider.CanQuery = false
    collider.Massless = true
    collider.CollisionGroup = "Default"
    collider.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.65, 0.02, 1, 1)
    collider.Parent = character

    local weld = Instance.new("WeldConstraint")
    weld.Name = "MW_RagdollFootColliderWeld"
    weld.Part0 = foot
    weld.Part1 = collider
    weld.Parent = collider
    return true
end

local function jointLimits(name)
    local n = name:gsub("%s+", "")
    if n == "Neck" then return 65, -80, 80 end
    if n == "Waist" or n == "RootJoint" or n == "Root" then return 75, -80, 80 end
    if n:find("Shoulder") or n:find("Hip") then return 140, -120, 120 end
    if n:find("Elbow") or n:find("Knee") then return 145, -10, 145 end
    return 150, -140, 140
end


function RagdollController.EnableRagdoll(character)
    if not character or not character.Parent or character:GetAttribute("MadWheelRagdoll") then
        return false
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or humanoid.Health <= 0 then
        return false
    end

    local motors = {}
    local animationJoints = {}
    local physicalSockets = {}
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("Motor6D") and object.Part0 and object.Part1 then
            table.insert(motors, object)
        elseif object:IsA("AnimationConstraint") then
            table.insert(animationJoints, object)
        elseif object:IsA("BallSocketConstraint") then
            table.insert(physicalSockets, object)
        end
    end

    if #motors == 0 and #animationJoints == 0 then
        warn("[MadWheel] Ragdoll aborted: no supported avatar joints in " .. character.Name)
        return false
    end

    -- An AJU AnimationConstraint alone is not a free ragdoll joint. Every
    -- animated joint must have a matching BallSocketConstraint to keep its
    -- two body parts physically connected after animation drive is removed.
    local physicalJointCount = 0
    for _, socket in ipairs(physicalSockets) do
        if socket.Attachment0 and socket.Attachment1 then
            physicalJointCount += 1
        end
    end

    for _, joint in ipairs(animationJoints) do
        local attachment0 = joint.Attachment0
        local attachment1 = joint.Attachment1
        if not attachment0 or not attachment1 then
            warn("[MadWheel] Ragdoll aborted: AJU joint is missing attachments: " .. joint:GetFullName())
            return false
        end

        local hasSocket = false
        for _, socket in ipairs(physicalSockets) do
            local socketPart0 = socket.Attachment0 and socket.Attachment0.Parent
            local socketPart1 = socket.Attachment1 and socket.Attachment1.Parent
            local jointPart0 = attachment0.Parent
            local jointPart1 = attachment1.Parent
            if (socketPart0 == jointPart0 and socketPart1 == jointPart1)
                or (socketPart0 == jointPart1 and socketPart1 == jointPart0) then
                hasSocket = true
                break
            end
        end

        if not hasSocket then
            local upper, lowerTwist, upperTwist = jointLimits(joint.Name)
            local socket = Instance.new("BallSocketConstraint")
            socket.Name = "MW_AJU_RagdollSocket_" .. joint.Name
            socket.Attachment0 = attachment0
            socket.Attachment1 = attachment1
            socket.LimitsEnabled = true
            socket.UpperAngle = upper
            socket.TwistLimitsEnabled = true
            socket.TwistLowerAngle = lowerTwist
            socket.TwistUpperAngle = upperTwist
            socket.MaxFrictionTorque = 0
            socket.Restitution = 0
            socket.Parent = character
            table.insert(physicalSockets, socket)
            physicalJointCount += 1
        end
    end

    if physicalJointCount == 0 and #motors == 0 then
        warn("[MadWheel] Ragdoll aborted: no physical joints available in " .. character.Name)
        return false
    end

    local expectedBodyPartCount = 0
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") and object ~= root
            and not object:FindFirstAncestorOfClass("Accessory") then
            expectedBodyPartCount += 1
        end
    end
    if expectedBodyPartCount < 4 then
        warn("[MadWheel] Ragdoll aborted: fewer than four collidable body parts in " .. character.Name)
        return false
    end

    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = true
    humanoid.AutoRotate = false
    humanoid.JumpPower = 0
    humanoid.JumpHeight = 0

    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then animate.Disabled = true end
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            track:Stop(0)
        end
    end

    -- Original avatar limbs are the only collidable body parts; no welded foot proxies.
    local collidableBodyPartCount = 0
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") then
            object.CollisionGroup = "Default"
            local accessory = object:FindFirstAncestorOfClass("Accessory")
            if accessory then
                object.CanCollide = false
                object.CanTouch = false
                object.Massless = true
            else
                object.Anchored = false
                object.CanCollide = object ~= root
                object.CanTouch = true
                object.Massless = object == root
                object.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.55, 0.05, 1, 1)
                if object.CanCollide then
                    collidableBodyPartCount += 1
                end
            end
        end
    end

    -- Keep AJU physical sockets enabled and let the paired AnimationConstraints
    -- enter force-free mode; this is the documented AJU ragdoll transition.
    for _, socket in ipairs(physicalSockets) do
        socket.Enabled = true
        socket.MaxFrictionTorque = 0
    end

    -- Stop animation tracks, but keep each AnimationConstraint enabled and
    -- non-kinematic with zero force/torque, matching the AJU ragdoll pattern.
    for _, joint in ipairs(animationJoints) do
        joint.MaxForce = 0
        joint.MaxTorque = 0
        joint.IsKinematic = false
        -- Keep the AJU constraint enabled in force-free mode. Its paired
        -- BallSocketConstraint supplies the physical articulation; disabling
        -- the AnimationConstraint is not the AJU ragdoll transition.
    end

    -- Legacy R6 / non-AJU rigs need their own physical joints.
    for _, motor in ipairs(motors) do
        local part0, part1 = motor.Part0, motor.Part1
        local a0 = Instance.new("Attachment")
        a0.Name = "MW_RagdollA0_" .. motor.Name
        a0.CFrame = motor.C0
        a0.Parent = part0

        local a1 = Instance.new("Attachment")
        a1.Name = "MW_RagdollA1_" .. motor.Name
        a1.CFrame = motor.C1
        a1.Parent = part1

        local noCollision = Instance.new("NoCollisionConstraint")
        noCollision.Name = "MW_RagdollNoCollision_" .. motor.Name
        noCollision.Part0 = part0
        noCollision.Part1 = part1
        noCollision.Parent = character

        local upper, lowerTwist, upperTwist = jointLimits(motor.Name)
        local socket = Instance.new("BallSocketConstraint")
        socket.Name = "MW_RagdollSocket_" .. motor.Name
        socket.Attachment0 = a0
        socket.Attachment1 = a1
        socket.LimitsEnabled = true
        socket.UpperAngle = upper
        socket.TwistLimitsEnabled = true
        socket.TwistLowerAngle = lowerTwist
        socket.TwistUpperAngle = upperTwist
        socket.MaxFrictionTorque = 0
        socket.Restitution = 0
        socket.Parent = character
        motor:Destroy()
        physicalJointCount += 1
    end

    local footColliderCount = 0
    for _, footName in ipairs({"LeftFoot", "RightFoot"}) do
        local foot = character:FindFirstChild(footName)
        if addFootContactCollider(character, foot) then
            footColliderCount += 1
        end
    end

    -- Each BallSocket-connected body segment is its own physics assembly.
    -- Keep every segment server-owned so server-applied forces and collisions
    -- are authoritative and consistent.
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") and not object.Anchored then
            pcall(function() object:SetNetworkOwner(nil) end)
        end
    end
    humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
    humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)
    -- Freeze automatic Humanoid transitions only after entering Ragdoll.
    -- Do not use PlatformStand: AJU joints remain free physical constraints.
    humanoid.EvaluateStateMachine = false

    -- Humanoid/AJU setup can reapply default non-colliding limb flags during
    -- the same spawn step. Reassert world collision after the physics state
    -- transition, before advertising the ragdoll as ready.
    RunService.Heartbeat:Wait()
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") then
            local accessory = object:FindFirstAncestorOfClass("Accessory")
            if object.Name == "MW_RagdollFootCollider" then
                object.CollisionGroup = "Default"
                object.CanCollide = true
                object.CanTouch = false
            elseif accessory then
                object.CanCollide = false
                object.CanTouch = false
            else
                object.CollisionGroup = "Default"
                object.CanCollide = object ~= root
                object.CanTouch = true
            end
        end
    end
    character:SetAttribute("MadWheelFootContactColliderCount", footColliderCount)
    character:SetAttribute("MadWheelPhysicalJointCount", physicalJointCount)
    character:SetAttribute("MadWheelCollidableBodyPartCount", collidableBodyPartCount)
    character:SetAttribute("MadWheelRagdoll", true)
    print(string.format("[MadWheel] Ragdoll active: %s | AJU=%d | Motor6D=%d | physical joints=%d | collidable body parts=%d",
        character.Name, #animationJoints, #motors, physicalJointCount, collidableBodyPartCount))
    return true
end

function RagdollController.ApplySpawnCollapse(character, seed)
    if not character or not character.Parent or not character:GetAttribute("MadWheelRagdoll") then
        return false
    end

    local pelvis = character:FindFirstChild("LowerTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
    if not pelvis or not pelvis:IsA("BasePart") or pelvis.Anchored then
        return false
    end

    local random = Random.new(seed or 1)
    local linearDirection = Vector3.new(
        random:NextNumber(-1, 1),
        0,
        random:NextNumber(-1, 1)
    )
    local angularAxis = Vector3.new(
        random:NextNumber(-1, 1),
        random:NextNumber(-0.25, 0.25),
        random:NextNumber(-1, 1)
    )
    if linearDirection.Magnitude < 0.01 then
        linearDirection = Vector3.xAxis
    end
    if angularAxis.Magnitude < 0.01 then
        angularAxis = Vector3.zAxis
    end

    local mass = pelvis.AssemblyMass
    pelvis:ApplyImpulse(linearDirection.Unit * mass * 1.0)
    pelvis:ApplyAngularImpulse(angularAxis.Unit * mass * 3.0)
    character:SetAttribute("MadWheelSpawnCollapse", true)
    return true
end

return RagdollController

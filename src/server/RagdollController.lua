-- AJU-first ragdoll activation, following the proven EasyRagdoll AJU pattern.
-- AJU avatars already ship with BallSocketConstraints and NoCollisionConstraints.
-- Do not rebuild their joint graph or overwrite Roblox's collision configuration.
local RagdollController = {}

local function ensureNoCollisionPair(character, part0, part1, name)
    if not part0 or not part1 then return end
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("NoCollisionConstraint") and object.Part0 and object.Part1 then
            if (object.Part0 == part0 and object.Part1 == part1)
                or (object.Part0 == part1 and object.Part1 == part0) then
                return
            end
        end
    end
    local constraint = Instance.new("NoCollisionConstraint")
    constraint.Name = name
    constraint.Part0 = part0
    constraint.Part1 = part1
    constraint.Parent = character
end

local function jointLimits(name)
    local n = name:gsub("%s+", "")
    if n == "Neck" then return 65, -80, 80 end
    if n == "Waist" or n == "RootJoint" or n == "Root" then return 75, -80, 80 end
    if n:find("Shoulder") or n:find("Hip") then return 140, -120, 120 end
    if n:find("Elbow") or n:find("Knee") then return 145, -10, 145 end
    return 150, -140, 140
end

function RagdollController.EnableRagdoll(character, mountedSeat)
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

    if #animationJoints == 0 and #motors == 0 then
        warn("[MadWheel] Ragdoll aborted: no supported avatar joints in " .. character.Name)
        return false
    end

    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.AutoRotate = false
    humanoid.JumpPower = 0
    humanoid.JumpHeight = 0

    local animate = character:FindFirstChild("Animate")
    if animate and animate:IsA("LocalScript") then
        animate.Disabled = true
    end
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            track:Stop(0)
        end
    end

    local physicalJointCount = 0
    local collidableBodyPartCount = 0

    if #animationJoints > 0 then
        -- AJU owns the BallSocket/NoCollision graph. Preserve it exactly.
        for _, socket in ipairs(physicalSockets) do
            if socket.Attachment0 and socket.Attachment1 and socket.Enabled then
                socket.MaxFrictionTorque = 0
                physicalJointCount += 1
            end
        end
        if physicalJointCount == 0 then
            warn("[MadWheel] Ragdoll aborted: AJU avatar has no enabled physical BallSocketConstraints")
            return false
        end

        for _, joint in ipairs(animationJoints) do
            if not joint.Attachment0 or not joint.Attachment1 then
                warn("[MadWheel] Ragdoll aborted: AJU joint is missing attachments: " .. joint:GetFullName())
                return false
            end
            joint.IsKinematic = false
            joint.MaxForce = 0
            joint.MaxTorque = 0
            joint.Enabled = false
        end

        -- The stock AJU graph omits some cross-leg pairs. Their feet and
        -- opposite lower legs can interpenetrate and push through the arena floor.
        local leftLegParts = {
            character:FindFirstChild("LeftUpperLeg"),
            character:FindFirstChild("LeftLowerLeg"),
            character:FindFirstChild("LeftFoot"),
        }
        local rightLegParts = {
            character:FindFirstChild("RightUpperLeg"),
            character:FindFirstChild("RightLowerLeg"),
            character:FindFirstChild("RightFoot"),
        }
        for _, leftPart in ipairs(leftLegParts) do
            for _, rightPart in ipairs(rightLegParts) do
                ensureNoCollisionPair(character, leftPart, rightPart, "MW_RagdollCrossLegNoCollision")
            end
        end

        -- Enable world collision on every physical body segment. AJU's built-in
        -- NoCollisionConstraints still suppress unwanted self-collisions.
        for _, object in ipairs(character:GetDescendants()) do
            if object:IsA("BasePart") then
                local accessory = object:FindFirstAncestorOfClass("Accessory")
                object.CollisionGroup = "Default"
                if accessory or object == root then
                    object.CanCollide = false
                    object.CanTouch = false
                else
                    object.CanCollide = true
                    object.CanTouch = true
                    collidableBodyPartCount += 1
                end
            end
        end
    else
        -- Legacy Motor6D fallback for rigs that do not use AJU.
        for _, object in ipairs(character:GetDescendants()) do
            if object:IsA("BasePart") then
                local accessory = object:FindFirstAncestorOfClass("Accessory")
                if accessory then
                    object.CanCollide = false
                    object.CanTouch = false
                    object.Massless = true
                else
                    object.Anchored = false
                    object.CollisionGroup = "Default"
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
    end

    -- Server-authoritative ownership follows the AJU reference implementation.
    pcall(function()
        root:SetNetworkOwner(nil)
    end)

    -- Keep mounted drivers in the seated state. NPC Humanoids can report a nil
    -- SeatPart even while VehicleSeat.Occupant is correct, so callers pass the
    -- confirmed seat explicitly instead of forcing a Ragdoll transition.
    local confirmedMountedSeat = mountedSeat
        and mountedSeat:IsA("VehicleSeat")
        and mountedSeat.Occupant == humanoid
    if not confirmedMountedSeat and not humanoid.SeatPart then
        humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)
    end
    humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
    humanoid.EvaluateStateMachine = false

    if #animationJoints > 0 then
        for _, object in ipairs(character:GetDescendants()) do
            if object:IsA("BasePart") and object ~= root
                and not object:FindFirstAncestorOfClass("Accessory") and object.CanCollide then
                collidableBodyPartCount += 1
            end
        end
    end

    character:SetAttribute("MadWheelFootContactColliderCount", 0)
    character:SetAttribute("MadWheelPhysicalJointCount", physicalJointCount)
    character:SetAttribute("MadWheelCollidableBodyPartCount", collidableBodyPartCount)
    character:SetAttribute("MadWheelRagdoll", true)
    print(string.format("[MadWheel] Ragdoll active: %s | AJU=%d | Motor6D=%d | physical joints=%d | collidable body parts=%d",
        character.Name, #animationJoints, #motors, physicalJointCount, collidableBodyPartCount))
    return true
end

function RagdollController.SecureMountedDriver(character, driveSeat)
    if not character or not character.Parent or not driveSeat or not driveSeat.Parent then
        return false
    end
    local torso = character:FindFirstChild("LowerTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
    if not torso or not torso:IsA("BasePart") then return false end

    -- Keep the pelvis seated on the chassis with compliant physical alignment.
    -- Limbs and head remain articulated; no rigid weld or body animation is used.
    local torsoAttachment = Instance.new("Attachment")
    torsoAttachment.Name = "MW_MountedTorsoAttachment"
    torsoAttachment.Parent = torso
    local seatAttachment = Instance.new("Attachment")
    seatAttachment.Name = "MW_MountedSeatAttachment"
    seatAttachment.CFrame = driveSeat.CFrame:ToObjectSpace(torso.CFrame)
    seatAttachment.Parent = driveSeat

    local align = Instance.new("AlignPosition")
    align.Name = "MW_MountedTorsoAnchor"
    align.Mode = Enum.PositionAlignmentMode.TwoAttachment
    align.Attachment0 = torsoAttachment
    align.Attachment1 = seatAttachment
    -- A rigid positional constraint keeps the pelvis seated without locking
    -- torso rotation; head and limbs remain fully articulated and floppy.
    align.RigidityEnabled = true
    align.ApplyAtCenterOfMass = true
    align.Responsiveness = 100
    align.MaxForce = math.max(driveSeat.AssemblyMass * workspace.Gravity * 40, 500000)
    align.MaxVelocity = 180
    align.Parent = torso

    local noCollision = Instance.new("NoCollisionConstraint")
    noCollision.Name = "MW_MountedSeatNoCollision"
    noCollision.Part0 = torso
    noCollision.Part1 = driveSeat
    noCollision.Parent = character
    character:SetAttribute("MadWheelMountedSecure", true)
    return true
end

function RagdollController.ReleaseMountedDriver(character)
    if not character or not character.Parent then return false end
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("AlignPosition") and object.Name == "MW_MountedTorsoAnchor" then
            local seatAttachment = object.Attachment1
            if seatAttachment and seatAttachment.Name == "MW_MountedSeatAttachment" then
                seatAttachment:Destroy()
            end
            object:Destroy()
        elseif object:IsA("Attachment") and object.Name == "MW_MountedTorsoAttachment" then
            object:Destroy()
        elseif object:IsA("NoCollisionConstraint") and object.Name == "MW_MountedSeatNoCollision" then
            object:Destroy()
        end
    end
    character:SetAttribute("MadWheelMountedSecure", false)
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

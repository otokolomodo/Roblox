-- On-foot active ragdoll: keep the original floppy BallSocket articulation,
-- and drive locomotion through bounded forces on the pelvis and upper legs.
-- Arms are deliberately untouched and remain fully passive.
local RunService = game:GetService("RunService")

local ActiveRagdollController = {}
local activeStates = {}

local WALK_SPEED = 10.0
local DRIVE_RESPONSE = 12.0
local MAX_DRIVE_FORCE = 2500
-- Locomotion is feedback-driven: step cadence follows actual commanded speed,
-- each foot is probed against the world, and the torso counter-rotates against
-- measured body tilt. This is not a canned walk animation.
local STRIDE_LENGTH = 3.2
local MAX_LEG_ACCELERATION = 7
local MAX_LEG_LIFT_ACCELERATION = 3.2
local HIP_SWING_ANGLE = math.rad(20)
local KNEE_FLEX_ANGLE = math.rad(32)
local ANKLE_CORRECTION_ANGLE = math.rad(12)
local JOINT_ANGULAR_STRENGTH = 8
local BALANCE_STRENGTH = 5
local JOINT_MAX_TORQUE = 550
local FOOT_PROBE_LENGTH = 1.25
local MIN_STEP_SPEED = 0.65
local ACTIVE_JOINT_NAMES = {"LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle", "Waist"}

local function makeForce(part, name)
    if not part or not part:IsA("BasePart") then return nil, nil end
    local attachment = Instance.new("Attachment")
    attachment.Name = name .. "Attachment"
    attachment.Parent = part

    local force = Instance.new("VectorForce")
    force.Name = name
    force.Attachment0 = attachment
    force.RelativeTo = Enum.ActuatorRelativeTo.World
    force.ApplyAtCenterOfMass = true
    force.Force = Vector3.zero
    force.Parent = part
    return force, attachment
end

local function makeUprightBalance(pelvis)
    local attachment = Instance.new("Attachment")
    attachment.Name = "MW_ActiveUprightAttachment"
    attachment.Parent = pelvis

    local balance = Instance.new("AlignOrientation")
    balance.Name = "MW_ActiveUprightBalance"
    balance.Mode = Enum.OrientationAlignmentMode.OneAttachment
    balance.Attachment0 = attachment
    balance.RigidityEnabled = false
    balance.Responsiveness = 8
    balance.MaxTorque = 40000
    balance.MaxAngularVelocity = 10
    balance.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis)
    balance.Parent = pelvis
    return balance, attachment
end

local function makeHeadDamping(head, torso)
    if not head or not torso then return nil, nil end
    local attachment = Instance.new("Attachment")
    attachment.Name = "MW_ActiveHeadDampingAttachment"
    attachment.Parent = head
    local damping = Instance.new("AlignOrientation")
    damping.Name = "MW_ActiveHeadDamping"
    damping.Mode = Enum.OrientationAlignmentMode.OneAttachment
    damping.Attachment0 = attachment
    damping.RigidityEnabled = false
    damping.Responsiveness = 2.5
    damping.MaxTorque = 1800
    damping.MaxAngularVelocity = 6
    damping.CFrame = torso.CFrame.Rotation
    damping.Parent = head
    return damping, attachment
end

local function addLegDrive(character, side)
    local part = character:FindFirstChild(side .. "UpperLeg")
        or character:FindFirstChild(side .. " Leg")
    if not part or not part:IsA("BasePart") then return nil end
    local force, attachment = makeForce(part, "MW_ActiveLegDrive" .. side)
    if not force then return nil end
    return { part = part, force = force, attachment = attachment }
end

local function indexActiveJoints(character)
    local joints = {}
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("AnimationConstraint") then
            joints[object.Name] = object
        end
    end
    return joints
end

local function setJointTarget(joint, transform, strength)
    if not joint then return end
    joint.IsKinematic = false
    joint.Transform = transform
    joint.AngularStrength = strength
    joint.AngularDamping = 8
    joint.MaxTorque = JOINT_MAX_TORQUE
    joint.MaxForce = 0
end

local function footGrounded(state, foot)
    if not foot or not foot.Parent then return false end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {state.character}
    return workspace:Raycast(foot.Position, Vector3.new(0, -FOOT_PROBE_LENGTH, 0), params) ~= nil
end

local function updateLegDrive(state, dt)
    local speed = state.direction.Magnitude * WALK_SPEED
    local phaseRate = math.max(0, speed - MIN_STEP_SPEED) / STRIDE_LENGTH
    state.gaitPhase = (state.gaitPhase + dt * phaseRate * math.pi * 2) % (math.pi * 2)
    local leftPhase = state.gaitPhase
    local rightPhase = (state.gaitPhase + math.pi) % (math.pi * 2)
    local leftSwing = math.max(0, math.sin(leftPhase))
    local rightSwing = math.max(0, math.sin(rightPhase))
    local leftGrounded = footGrounded(state, state.leftFoot)
    local rightGrounded = footGrounded(state, state.rightFoot)

    -- During stance, keep the leg near extension. During swing, flex the knee
    -- and lift the thigh; ground contact suppresses the lift immediately.
    local leftLift = leftGrounded and 0 or leftSwing
    local rightLift = rightGrounded and 0 or rightSwing
    setJointTarget(state.joints.LeftHip,
        CFrame.Angles(math.sin(leftPhase) * HIP_SWING_ANGLE, 0, 0),
        JOINT_ANGULAR_STRENGTH)
    setJointTarget(state.joints.RightHip,
        CFrame.Angles(math.sin(rightPhase) * HIP_SWING_ANGLE, 0, 0),
        JOINT_ANGULAR_STRENGTH)
    setJointTarget(state.joints.LeftKnee,
        CFrame.Angles(leftLift * KNEE_FLEX_ANGLE, 0, 0),
        JOINT_ANGULAR_STRENGTH)
    setJointTarget(state.joints.RightKnee,
        CFrame.Angles(rightLift * KNEE_FLEX_ANGLE, 0, 0),
        JOINT_ANGULAR_STRENGTH)

    -- Feet actively oppose excessive pitch/roll while remaining articulated.
    local leftAnkle = state.joints.LeftAnkle
    local rightAnkle = state.joints.RightAnkle
    local bodyUp = state.pelvis.CFrame.UpVector
    local pitchError = math.atan2(bodyUp.Z, bodyUp.Y)
    local rollError = math.atan2(bodyUp.X, bodyUp.Y)
    local ankleTarget = CFrame.Angles(
        math.clamp(-pitchError, -ANKLE_CORRECTION_ANGLE, ANKLE_CORRECTION_ANGLE),
        0,
        math.clamp(-rollError, -ANKLE_CORRECTION_ANGLE, ANKLE_CORRECTION_ANGLE))
    setJointTarget(leftAnkle, ankleTarget, JOINT_ANGULAR_STRENGTH * 0.5)
    setJointTarget(rightAnkle, ankleTarget, JOINT_ANGULAR_STRENGTH * 0.5)

    -- A weak waist counter-torque damps body pitch/roll without freezing it.
    setJointTarget(state.joints.Waist,
        CFrame.Angles(
            math.clamp(-pitchError * 0.35, -math.rad(12), math.rad(12)),
            0,
            math.clamp(-rollError * 0.35, -math.rad(12), math.rad(12))),
        BALANCE_STRENGTH)

    if state.leftLeg and state.leftLeg.part.Parent then
        local mass = state.leftLeg.part.AssemblyMass
        state.leftLeg.force.Force = state.direction * (mass * MAX_LEG_ACCELERATION * (leftGrounded and 0.15 or 0.35))
            + Vector3.new(0, leftLift * mass * MAX_LEG_LIFT_ACCELERATION, 0)
    end
    if state.rightLeg and state.rightLeg.part.Parent then
        local mass = state.rightLeg.part.AssemblyMass
        state.rightLeg.force.Force = state.direction * (mass * MAX_LEG_ACCELERATION * (rightGrounded and 0.15 or 0.35))
            + Vector3.new(0, rightLift * mass * MAX_LEG_LIFT_ACCELERATION, 0)
    end
end
function ActiveRagdollController.Start(character)
    if not character or not character.Parent or not character:GetAttribute("MadWheelRagdoll") then
        return false
    end
    ActiveRagdollController.Stop(character, "active")

    local pelvis = character:FindFirstChild("LowerTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not pelvis or not pelvis:IsA("BasePart") or not humanoid then return false end

    -- Drive every independent AJU body assembly. A pelvis-only force cannot
    -- reliably move a fully floppy 15-part ragdoll across floor contact friction.
    local driveForces = {}
    local seenAssemblies = {}
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide
            and not part:FindFirstAncestorOfClass("Accessory") then
            local assembly = part.AssemblyRootPart or part
            if not seenAssemblies[assembly] then
                seenAssemblies[assembly] = true
                local force, attachment = makeForce(assembly, "MW_ActiveBodyDrive")
                if force then
                    table.insert(driveForces, {part = assembly, force = force, attachment = attachment})
                end
            end
        end
    end
    if #driveForces == 0 then return false end

    local leftLeg = addLegDrive(character, "Left")
    local rightLeg = addLegDrive(character, "Right")
    local balance, balanceAttachment = makeUprightBalance(pelvis)
    local head = character:FindFirstChild("Head")
    local torso = character:FindFirstChild("UpperTorso") or pelvis
    local headDamping, headDampingAttachment = makeHeadDamping(head, torso)
    local joints = indexActiveJoints(character)
    for _, jointName in ipairs(ACTIVE_JOINT_NAMES) do
        local joint = joints[jointName]
        if joint then
            joint.Enabled = true
            joint.IsKinematic = false
            joint.MaxForce = 0
            joint.MaxTorque = JOINT_MAX_TORQUE
            joint.AngularStrength = JOINT_ANGULAR_STRENGTH
            joint.AngularDamping = 5
        end
    end

    local state = {
        character = character,
        pelvis = pelvis,
        humanoid = humanoid,
        driveForces = driveForces,
        leftLeg = leftLeg,
        rightLeg = rightLeg,
        balance = balance,
        balanceAttachment = balanceAttachment,
        headDamping = headDamping,
        headDampingAttachment = headDampingAttachment,
        head = head,
        torso = torso,
        joints = joints,
        leftFoot = character:FindFirstChild("LeftFoot"),
        rightFoot = character:FindFirstChild("RightFoot"),
        direction = Vector3.zero,
        gaitPhase = 0,
    }
    activeStates[character] = state
    character:SetAttribute("MadWheelRagdollMode", "active")
    -- Keep the AJU Ragdoll state and Humanoid state machine active; locomotion
    -- is applied through physical forces and joint targets, not PlatformStand.
    humanoid.AutoRotate = false

    state.connection = RunService.Heartbeat:Connect(function(dt)
        if not character.Parent or humanoid.Health <= 0 or not pelvis.Parent then
            ActiveRagdollController.Stop(character)
            return
        end

        local velocity = pelvis.AssemblyLinearVelocity
        local horizontalVelocity = Vector3.new(velocity.X, 0, velocity.Z)
        local targetVelocity = state.direction * WALK_SPEED
        local acceleration = (targetVelocity - horizontalVelocity) * DRIVE_RESPONSE
        local totalMass = 0
        for _, driveItem in ipairs(state.driveForces) do
            totalMass += driveItem.part.AssemblyMass
        end
        local force = Vector3.new(acceleration.X, 0, acceleration.Z) * totalMass
        if force.Magnitude > MAX_DRIVE_FORCE then
            acceleration *= MAX_DRIVE_FORCE / force.Magnitude
            force = Vector3.new(acceleration.X, 0, acceleration.Z) * totalMass
        end
        for _, driveItem in ipairs(state.driveForces) do
            driveItem.force.Force = Vector3.new(acceleration.X, 0, acceleration.Z)
                * driveItem.part.AssemblyMass
        end

        -- Keep the torso upright even while idle. The target follows the
        -- movement heading, but the arms and head remain passive AJU joints.
        local facing = state.direction.Magnitude > 0.08
            and state.direction.Unit
            or Vector3.new(pelvis.CFrame.LookVector.X, 0, pelvis.CFrame.LookVector.Z)
        if facing.Magnitude < 0.01 then facing = Vector3.new(0, 0, -1) end
        state.balance.CFrame = CFrame.lookAt(Vector3.zero, facing.Unit, Vector3.yAxis)
        if state.headDamping and state.head and state.head.Parent and state.torso and state.torso.Parent then
            state.headDamping.CFrame = state.torso.CFrame.Rotation
        end

        -- Keep a low-gain standing leg pose at rest; gait advances while moving.
        updateLegDrive(state, dt)
        if state.direction.Magnitude <= 0.08 then
            if state.leftLeg then state.leftLeg.force.Force = Vector3.zero end
            if state.rightLeg then state.rightLeg.force.Force = Vector3.zero end
        end
        character:SetAttribute("MadWheelActiveDriveForce", force.Magnitude)
    end)

    return true
end

function ActiveRagdollController.SetMoveDirection(character, direction)
    local state = activeStates[character]
    if not state or typeof(direction) ~= "Vector3" then return false end
    local flat = Vector3.new(direction.X, 0, direction.Z)
    state.direction = flat.Magnitude > 1 and flat.Unit or flat
    return true
end

function ActiveRagdollController.Jump(character)
    if not character or not character.Parent or not character:GetAttribute("MadWheelRagdoll") then
        return false
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return false end

    local state = activeStates[character]
    local leftFoot = state and state.leftFoot or character:FindFirstChild("LeftFoot")
    local rightFoot = state and state.rightFoot or character:FindFirstChild("RightFoot")
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}

    local function isNearGround(part, distance)
        return part and workspace:Raycast(part.Position, Vector3.new(0, -distance, 0), params) ~= nil
    end

    -- A collapsed body may have both feet raised while its torso, hand, or
    -- shoulder is on the floor. Jump from any actual body contact, not only
    -- from a controller cache or the pelvis.
    local grounded = isNearGround(leftFoot, 2.5) or isNearGround(rightFoot, 2.5)
    if not grounded then
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide
                and not part:FindFirstAncestorOfClass("Accessory") then
                if isNearGround(part, 2.5) then
                    grounded = true
                    break
                end
            end
        end
    end
    if not grounded then return false end

    -- AJU BallSocket joints create multiple physical assemblies. Distribute the
    -- jump impulse so the whole floppy body lifts together rather than only the pelvis.
    local seenAssemblies = {}
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide
            and not part:FindFirstAncestorOfClass("Accessory") then
            local assembly = part.AssemblyRootPart or part
            if not seenAssemblies[assembly] then
                seenAssemblies[assembly] = true
                assembly:ApplyImpulse(Vector3.new(0, assembly.AssemblyMass * 42, 0))
            end
        end
    end
    return true
end

local function destroyLegDrive(leg)
    if not leg then return end
    if leg.force then leg.force:Destroy() end
    if leg.attachment then leg.attachment:Destroy() end
end

function ActiveRagdollController.Stop(character, nextMode)
    local state = activeStates[character]
    if state then
        activeStates[character] = nil
        if state.connection then state.connection:Disconnect() end
        for _, driveItem in ipairs(state.driveForces or {}) do
            if driveItem.force then driveItem.force:Destroy() end
            if driveItem.attachment then driveItem.attachment:Destroy() end
        end
        destroyLegDrive(state.leftLeg)
        destroyLegDrive(state.rightLeg)
        if state.balance then state.balance:Destroy() end
        if state.balanceAttachment then state.balanceAttachment:Destroy() end
        if state.headDamping then state.headDamping:Destroy() end
        if state.headDampingAttachment then state.headDampingAttachment:Destroy() end
        for jointName, joint in pairs(state.joints) do
            joint.Transform = CFrame.identity
            joint.MaxTorque = 0
            joint.AngularStrength = 0
            if table.find(ACTIVE_JOINT_NAMES, jointName) then
                joint.Enabled = false
            end
        end
    end
    if character and character.Parent and character:GetAttribute("MadWheelRagdoll") then
        character:SetAttribute("MadWheelRagdollMode", nextMode or "passive")
    end
    return state ~= nil
end

return ActiveRagdollController

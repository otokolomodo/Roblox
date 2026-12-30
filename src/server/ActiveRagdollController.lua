-- On-foot active ragdoll: keep the original floppy BallSocket articulation,
-- and drive locomotion through bounded forces on the pelvis and upper legs.
-- Arms are deliberately untouched and remain fully passive.
local RunService = game:GetService("RunService")

local ActiveRagdollController = {}
local activeStates = {}

local WALK_SPEED = 4.0
local DRIVE_RESPONSE = 5.0
local MAX_DRIVE_FORCE = 2500
local GAIT_FREQUENCY = 1.65
local MAX_LEG_ACCELERATION = 10
local MAX_LEG_LIFT_ACCELERATION = 5
local HIP_SWING_ANGLE = math.rad(24)
local KNEE_FLEX_ANGLE = math.rad(34)
local JOINT_ANGULAR_STRENGTH = 28
local JOINT_MAX_TORQUE = 1800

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
    joint.AngularDamping = 5
    joint.MaxTorque = JOINT_MAX_TORQUE
    joint.MaxForce = 0
end

local function updateLegDrive(state, phase)
    local left = math.sin(phase)
    local right = math.sin(phase + math.pi)
    local leftSwing = math.max(0, left)
    local rightSwing = math.max(0, right)

    setJointTarget(state.joints.LeftHip, CFrame.Angles(left * HIP_SWING_ANGLE, 0, 0), JOINT_ANGULAR_STRENGTH)
    setJointTarget(state.joints.RightHip, CFrame.Angles(right * HIP_SWING_ANGLE, 0, 0), JOINT_ANGULAR_STRENGTH)
    setJointTarget(state.joints.LeftKnee, CFrame.Angles(leftSwing * KNEE_FLEX_ANGLE, 0, 0), JOINT_ANGULAR_STRENGTH)
    setJointTarget(state.joints.RightKnee, CFrame.Angles(rightSwing * KNEE_FLEX_ANGLE, 0, 0), JOINT_ANGULAR_STRENGTH)

    local sway = math.sin(phase * 0.5) * math.rad(5)
    setJointTarget(state.joints.Waist, CFrame.Angles(0, 0, -sway), JOINT_ANGULAR_STRENGTH * 0.45)

    if state.leftLeg and state.leftLeg.part.Parent then
        local mass = state.leftLeg.part.AssemblyMass
        state.leftLeg.force.Force = state.direction * (left * mass * MAX_LEG_ACCELERATION)
            + Vector3.new(0, leftSwing * mass * MAX_LEG_LIFT_ACCELERATION, 0)
    end
    if state.rightLeg and state.rightLeg.part.Parent then
        local mass = state.rightLeg.part.AssemblyMass
        state.rightLeg.force.Force = state.direction * (right * mass * MAX_LEG_ACCELERATION)
            + Vector3.new(0, rightSwing * mass * MAX_LEG_LIFT_ACCELERATION, 0)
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

    local drive, attachment = makeForce(pelvis, "MW_ActivePelvisDrive")
    if not drive then return false end
    local leftLeg = addLegDrive(character, "Left")
    local rightLeg = addLegDrive(character, "Right")

    local state = {
        character = character,
        pelvis = pelvis,
        humanoid = humanoid,
        attachment = attachment,
        drive = drive,
        leftLeg = leftLeg,
        rightLeg = rightLeg,
        joints = indexActiveJoints(character),
        direction = Vector3.zero,
        gaitPhase = 0,
    }
    activeStates[character] = state
    character:SetAttribute("MadWheelRagdollMode", "active")
    humanoid.PlatformStand = true
    humanoid.EvaluateStateMachine = false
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
        local force = Vector3.new(acceleration.X, 0, acceleration.Z) * pelvis.AssemblyMass
        if force.Magnitude > MAX_DRIVE_FORCE then
            force = force.Unit * MAX_DRIVE_FORCE
        end
        drive.Force = force

        if state.direction.Magnitude > 0.08 then
            state.gaitPhase = (state.gaitPhase + dt * GAIT_FREQUENCY * math.pi * 2) % (math.pi * 2)
            updateLegDrive(state, state.gaitPhase)
        else
            if leftLeg then leftLeg.force.Force = Vector3.zero end
            if rightLeg then rightLeg.force.Force = Vector3.zero end
            for _, joint in pairs(state.joints) do
                joint.Transform = CFrame.identity
                joint.MaxTorque = 0
                joint.AngularStrength = 0
            end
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
    local state = activeStates[character]
    if not state then return false end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}
    local grounded = workspace:Raycast(state.pelvis.Position, Vector3.new(0, -5, 0), params) ~= nil
    if not grounded then return false end
    state.pelvis:ApplyImpulse(Vector3.new(0, state.pelvis.AssemblyMass * 18, 0))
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
        if state.drive then state.drive:Destroy() end
        if state.attachment then state.attachment:Destroy() end
        destroyLegDrive(state.leftLeg)
        destroyLegDrive(state.rightLeg)
        for _, joint in pairs(state.joints) do
            joint.Transform = CFrame.identity
            joint.MaxTorque = 0
            joint.AngularStrength = 0
        end
    end
    if character and character.Parent and character:GetAttribute("MadWheelRagdoll") then
        character:SetAttribute("MadWheelRagdollMode", nextMode or "passive")
    end
    return state ~= nil
end

return ActiveRagdollController

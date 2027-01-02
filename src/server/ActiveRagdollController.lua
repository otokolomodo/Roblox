-- Half Sword-inspired active ragdoll locomotion foundation.
-- One hidden pelvis controller drives the articulated physical body through a
-- compliant tether. AJU BallSocketConstraints remain the only limb solver.
local RunService = game:GetService("RunService")

local ActiveRagdollController = {}
local activeStates = {}

local TETHER_RESPONSIVENESS = 100
local TETHER_MAX_FORCE = 5000000
local UPRIGHT_RESPONSIVENESS = 9
local UPRIGHT_MAX_TORQUE = 90000
local STANDING_HEIGHT_BIAS = 0.0

local function makeAttachment(parent, name, cframe)
    local attachment = Instance.new("Attachment")
    attachment.Name = name
    attachment.CFrame = cframe or CFrame.identity
    attachment.Parent = parent
    return attachment
end


local STEP_INTERVAL = 0.24
local PLANT_CONTACT_TIMEOUT = 0.06
local JUMP_RECOVERY_TIMEOUT = 1.25
local JUMP_LANDING_HORIZONTAL_SPEED = 0.65
local STEP_DURATION = 0.30
local STEP_LENGTH = 1.05
local STEP_STANCE_WIDTH = 0.55
local STEP_LIFT = 1.0
local FOOT_SERVO_FORCE = 600000
local STEP_IMPULSE_SPEED = 7.2
local WALK_SPEED_LIMIT = 14
local INPUT_WALK_SPEED = 9.5
local INPUT_DRIVE_RESPONSE = 16
local INPUT_ACCELERATION = 22
local INPUT_BRAKE_ACCELERATION = 10
local INPUT_LATERAL_ACCELERATION = 12
local INPUT_TURN_RESPONSIVENESS = 12.5
local JUMP_LAUNCH_FLIP_IMPULSE = 16.0
local AIR_CONTROL_TORQUE = 3.0
local FOOT_SERVO_RESPONSE = 120
local HIP_STANCE_SPLAY = math.rad(3)
local KNEE_FLEX_ANGLE = math.rad(108)
local NEUTRAL_BRAKE_RESPONSE = 8
local TURN_RESPONSIVENESS = 30
local TORSO_MAX_SPRING_TORQUE = 180000
local TORSO_ACCEL_LEAN_SCALE = 0.012
local TORSO_MAX_LEAN = math.rad(20)
local TORSO_HARD_LIMIT = math.rad(60)
local TORSO_LIMIT_STIFFNESS = 45000
local TORSO_LIMIT_DAMPING = 2200

local function createLegPoseActuator(part, side, segment)
    if not part or not part:IsA("BasePart") then return nil end
    local attachment = makeAttachment(part, "MW_" .. side .. segment .. "PoseAttachment")
    local align = Instance.new("AlignOrientation")
    align.Name = "MW_" .. side .. segment .. "Pose"
    align.Mode = Enum.OrientationAlignmentMode.OneAttachment
    align.Attachment0 = attachment
    align.RigidityEnabled = false
    align.Responsiveness = 22
    align.MaxTorque = 110000
    align.MaxAngularVelocity = 20
    align.CFrame = CFrame.identity
    align.Parent = part
    return {part = part, attachment = attachment, align = align, side = side, segment = segment}
end

local function createFootActuator(character, foot, side)
    if not foot or not foot:IsA("BasePart") then return nil end
    local attachment = makeAttachment(foot, "MW_" .. side .. "FootStepAttachment")
    local align = Instance.new("AlignPosition")
    align.Name = "MW_" .. side .. "FootStepServo"
    align.Mode = Enum.PositionAlignmentMode.OneAttachment
    align.Attachment0 = attachment
    align.ApplyAtCenterOfMass = false
    align.RigidityEnabled = false
    align.Responsiveness = FOOT_SERVO_RESPONSE
    align.MaxForce = FOOT_SERVO_FORCE
    align.MaxVelocity = 60
    align.Enabled = false
    align.Parent = foot

    return {part = foot, attachment = attachment, align = align, side = side}
end

local function makeGroundParams(character)
    local params = RaycastParams.new()
    params.RespectCanCollide = true
    local arena = workspace:FindFirstChild("GeneratedArena")
    local floor = arena and arena:FindFirstChild("ArenaCollisionFloor")
    local bowl = arena and arena:FindFirstChild("BowlSurface")
    local groundTargets = {}
    if floor and floor:IsA("BasePart") then table.insert(groundTargets, floor) end
    if bowl then table.insert(groundTargets, bowl) end
    if #groundTargets > 0 then
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = groundTargets
    else
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character}
    end
    return params
end

local function findGround(character, point)
    local params = makeGroundParams(character)
    return workspace:Raycast(point + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
end

local function isFootGrounded(character, foot)
    local params = makeGroundParams(character)
    -- Start above the foot, not inside the floor: the planted target can be
    -- within a few hundredths of a stud of the surface, where an origin below
    -- the sole can begin inside the collision part and miss the ground ray.
    local rayOrigin = foot.Position + Vector3.new(0, foot.Size.Y * 0.5 + 0.12, 0)
    local rayLength = foot.Size.Y + 0.6
    return workspace:Raycast(rayOrigin, Vector3.new(0, -rayLength, 0), params) ~= nil
end

local function beginFootStep(state, footState, now)
    local root = state.controller.capsule
    local direction = state.direction.Magnitude > 0.035 and state.direction.Unit
        or Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
    if direction.Magnitude < 0.01 then return end
    local side = footState.side == "Left" and -1 or 1
    local lateral = direction:Cross(Vector3.yAxis) * side * STEP_STANCE_WIDTH
    local start = footState.part.Position
    local desired = root.Position + direction * STEP_LENGTH + lateral
    state.stepAttempts = (state.stepAttempts or 0) + 1
    local hit = findGround(state.character, desired)
    if not hit then
        state.stepGroundMisses = (state.stepGroundMisses or 0) + 1
        return false
    end
    footState.start = start
    footState.finish = hit.Position + Vector3.new(0, math.max(0.04, footState.part.Size.Y * 0.5 + 0.02), 0)
    footState.groundName = hit.Instance.Name
    footState.groundY = hit.Position.Y
    footState.started = now
    footState.stepAlpha = 0
    footState.stepping = true
    footState.initialPlanting = false
    footState.landingPending = false
    footState.planted = false
    footState.align.Enabled = true
    footState.align.RigidityEnabled = false
    footState.part:ApplyImpulse(Vector3.new(0, footState.part.AssemblyMass * 3.5, 0))
    return true
end

local function recoverFootPlantAfterJump(state, now)
    if not state.jumpRecoveryPending or not state.jumpHasLeftGround then return end
    local recovered = 0
    local expectedFeet = 0
    for _, foot in ipairs(state.feet) do
        if not state.fracturedBones[foot.part.Name] then expectedFeet += 1 end
    end
    for _, foot in ipairs(state.feet) do
        local hit = findGround(state.character, foot.part.Position)
        if hit and not state.fracturedBones[foot.part.Name] then
            local targetY = hit.Position.Y + foot.part.Size.Y * 0.5 + 0.02
            local clearance = foot.part.Position.Y - targetY
            local verticalSpeed = math.abs(foot.part.AssemblyLinearVelocity.Y)
            if clearance >= -0.12 and clearance <= 0.38 and verticalSpeed <= 6 then
                foot.align.Position = Vector3.new(foot.part.Position.X, targetY, foot.part.Position.Z)
                foot.align.RigidityEnabled = false
                foot.align.Enabled = true
                foot.stepping = false
                foot.stepAlpha = 0
                foot.initialPlanting = true
                foot.landingPending = false
                foot.planted = true
                foot.plantStarted = now
                foot.finish = foot.align.Position
                foot.groundName = hit.Instance.Name
                foot.groundY = hit.Position.Y
                recovered += 1
            end
        end
    end
    local controllerGrounded = findGround(state.character, state.controller.capsule.Position) ~= nil
        and math.abs(state.controller.capsule.AssemblyLinearVelocity.Y) <= 2.5
    local recoveryExpired = now - (state.jumpRecoveryStartedAt or now) >= JUMP_RECOVERY_TIMEOUT
    if recovered < expectedFeet and controllerGrounded and recoveryExpired then
        -- Recover both feet to the traced floor after a missed/uneven landing;
        -- never leave the gait permanently suspended in airborne mode.
        for _, foot in ipairs(state.feet) do
            local hit = findGround(state.character, foot.part.Position)
            if hit and not state.fracturedBones[foot.part.Name] then
                local target = hit.Position + Vector3.new(0, foot.part.Size.Y * 0.5 + 0.02, 0)
                foot.align.Position = target
                foot.align.Enabled = true
                foot.align.RigidityEnabled = false
                foot.stepping = false
                foot.initialPlanting = true
                foot.landingPending = false
                foot.planted = true
                foot.finish = target
                foot.groundY = hit.Position.Y
                recovered += 1
            end
        end
    end
    if recovered >= expectedFeet then
        state.jumpRecoveryPending = false
        state.jumpInProgress = false
        state.jumpRecoveryStartedAt = nil
        state.jumpHasLeftGround = false
        state.jumpStartY = nil
        state.controller.orientation.Enabled = true
        if state.torsoStabilizer then state.torsoStabilizer.spring.Enabled = true end
        state.lastGroundedAt = now
        local rootVelocity = state.controller.capsule.AssemblyLinearVelocity
        if state.inputMagnitude <= 0.035
            and Vector3.new(rootVelocity.X, 0, rootVelocity.Z).Magnitude < JUMP_LANDING_HORIZONTAL_SPEED then
            state.controller.capsule.AssemblyLinearVelocity = Vector3.new(0, rootVelocity.Y, 0)
        end
    end
end

local function updateFootSteps(state, now)
    local moving = state.direction.Magnitude > 0.035

    for _, foot in ipairs(state.feet) do
        if foot.stepping and not state.fracturedBones[foot.part.Name] then
            local alpha = math.clamp((now - foot.started) / STEP_DURATION, 0, 1)
            foot.stepAlpha = alpha
            local easedAlpha = alpha * alpha * (3 - 2 * alpha)
            local arc = math.sin(alpha * math.pi) * STEP_LIFT
            foot.align.Position = foot.start:Lerp(foot.finish, easedAlpha) + Vector3.new(0, arc, 0)
            local floorY = foot.groundY or 0
            local lift = foot.part.Position.Y - foot.part.Size.Y * 0.5 - floorY
            state.maxObservedFootLift = math.max(state.maxObservedFootLift or 0, lift)
            if alpha >= 1 then
                foot.align.Position = foot.finish
                foot.align.Enabled = true
                foot.align.RigidityEnabled = true
                foot.stepping = false
                foot.stepAlpha = 0
                foot.planted = true
                foot.initialPlanting = true
                foot.landingPending = true
                foot.plantStarted = now
                foot.lastLanding = now
                state.stepCount += 1
            end
        elseif foot.initialPlanting and not state.fracturedBones[foot.part.Name] then
            local contact = isFootGrounded(state.character, foot.part)
            -- A foot servo can settle a fraction above the floor and miss the
            -- narrow contact ray. Its traced landing target is still valid;
            -- after a short grace period accept a close landing so gait cannot
            -- remain permanently parked in initialPlanting.
            local closeToLanding = foot.finish
                and (foot.part.Position - foot.finish).Magnitude <= 0.55
            if contact or (now - (foot.plantStarted or now) >= PLANT_CONTACT_TIMEOUT and closeToLanding) then
                foot.initialPlanting = false
                foot.planted = true
                if foot.landingPending then
                    foot.landingPending = false
                    if state.direction.Magnitude > 0.035 then
                        local root = state.controller.capsule
                        local velocity = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
                        local velocityAlongInput = velocity:Dot(state.direction.Unit)
                        local speedScale = math.clamp(1 - velocityAlongInput / WALK_SPEED_LIMIT, 0, 1)
                        if speedScale > 0.05 then
                            local stepImpulse = foot.part.AssemblyMass * STEP_IMPULSE_SPEED * speedScale
                            foot.part:ApplyImpulse(-state.direction.Unit * stepImpulse * 0.25)
                            local pelvis = state.pelvis
                            pelvis:ApplyImpulse(state.direction.Unit * pelvis.AssemblyMass
                                * STEP_IMPULSE_SPEED * speedScale * 1.0)
                            root:ApplyImpulse(state.direction.Unit * root.AssemblyMass
                                * STEP_IMPULSE_SPEED * speedScale * 3.0)
                            state.stepImpulseCount += 1
                        end
                    end
                end
            end
        end
    end

    if moving and now >= state.nextStep then
        local foot = state.feet[state.nextFoot]
        if foot and not foot.stepping and not state.fracturedBones[foot.part.Name] then
            if beginFootStep(state, foot, now) then
                state.nextFoot = state.nextFoot == 1 and 2 or 1
                state.nextStep = now + STEP_INTERVAL / math.max(state.direction.Magnitude, 0.4)
            else
                state.nextStep = now + 0.08
            end
        end
    end
end


local PELVIS_SUPPORT_FRACTION = 0.4
local PELVIS_TARGET_HEIGHT_OFFSET = 0.25
local function updatePelvisTetherTarget(state, deltaTime)
    local leftState = state.feet[1]
    local rightState = state.feet[2]
    if not leftState or not rightState then return end

    local leftPosition = leftState.part.Position
    local rightPosition = rightState.part.Position
    local forward = state.facing
    if forward.Magnitude < 0.01 then forward = Vector3.new(0, 0, -1) end
    forward = forward.Unit
    local leftProjection = leftPosition:Dot(forward)
    local rightProjection = rightPosition:Dot(forward)
    local rearPosition, frontPosition
    if leftProjection <= rightProjection then
        rearPosition, frontPosition = leftPosition, rightPosition
    else
        rearPosition, frontPosition = rightPosition, leftPosition
    end

    -- Put the pelvis target at 2/5 of the current rear-to-front support span.
    -- Do not low-pass this world-space target: smoothing creates a large lag
    -- behind the feet at mobile walking speed and can pull the tether backward.
    local supportSpan = math.abs(frontPosition:Dot(forward) - rearPosition:Dot(forward))
    -- In double support the feet are side-by-side, not front-to-rear. Keep
    -- the target centered laterally until a real fore/aft stride develops.
    local supportPosition = supportSpan > 0.15
        and rearPosition:Lerp(frontPosition, PELVIS_SUPPORT_FRACTION)
        or leftPosition:Lerp(rightPosition, 0.5)
    local capsule = state.controller.capsule
    local targetWorld = Vector3.new(supportPosition.X, capsule.Position.Y - PELVIS_TARGET_HEIGHT_OFFSET, supportPosition.Z)
    state.pelvisTargetPosition = targetWorld
    state.controller.targetPart.Position = targetWorld
end

local function createHeadLookController(head)
    if not head or not head:IsA("BasePart") then return nil end
    local attachment = makeAttachment(head, "MW_HeadLookAttachment")
    local align = Instance.new("AlignOrientation")
    align.Name = "MW_HeadCameraLook"
    align.Mode = Enum.OrientationAlignmentMode.OneAttachment
    align.Attachment0 = attachment
    align.RigidityEnabled = false
    align.Responsiveness = 24
    align.MaxTorque = 26000
    align.MaxAngularVelocity = 18
    align.Parent = head
    return {attachment = attachment, align = align}
end

local function createSoftBodyStabilizer(part, name)
    if not part or not part:IsA("BasePart") then return nil end
    local attachment = makeAttachment(part, name .. "Attachment")
    -- A compliant orientation spring follows the bounded lean target while
    -- retaining finite angular speed and torque so impacts remain physical.
    local spring = Instance.new("AlignOrientation")
    spring.Name = name
    spring.Mode = Enum.OrientationAlignmentMode.OneAttachment
    spring.Attachment0 = attachment
    spring.RigidityEnabled = false
    spring.Responsiveness = 18
    spring.MaxTorque = TORSO_MAX_SPRING_TORQUE
    spring.MaxAngularVelocity = 12
    spring.CFrame = part.CFrame.Rotation
    spring.Parent = part
    return {part = part, attachment = attachment, spring = spring}
end

local function createPelvisController(character, pelvis)
    local capsule = Instance.new("Part")
    capsule.Name = "MW_HalfSwordPelvisController"
    -- Roblox cylinders have their long axis along local X. With the
    -- heading frame below that made this hidden support lie sideways and
    -- destabilize the ragdoll. Use an upright rounded-proxy block instead.
    capsule.Shape = Enum.PartType.Block
    capsule.Size = Vector3.new(1.0, 1.0, 1.0)
    capsule.Transparency = 1
    capsule.CastShadow = false
    capsule.CanCollide = true
    capsule.CanTouch = false
    capsule.CanQuery = false
    capsule.CollisionGroup = "Default"
    capsule.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.65, 0.02, 1, 1)
    capsule.Massless = false
    capsule.Anchored = false
    local initialFacing = Vector3.new(pelvis.CFrame.LookVector.X, 0, pelvis.CFrame.LookVector.Z)
    if initialFacing.Magnitude < 0.01 then initialFacing = Vector3.new(0, 0, -1) end
    local ground = findGround(character, pelvis.Position)
    local upperLeg = character:FindFirstChild("LeftUpperLeg")
    local lowerLeg = character:FindFirstChild("LeftLowerLeg")
    local foot = character:FindFirstChild("LeftFoot")
    local standingHeight = upperLeg and lowerLeg and foot
        and (upperLeg.Size.Y + lowerLeg.Size.Y + foot.Size.Y * 0.5 + pelvis.Size.Y * 0.5 + 0.12)
        or 3.15
    standingHeight += STANDING_HEIGHT_BIAS
    capsule.Size = Vector3.new(1.0, standingHeight * 2, 1.0)
    local controllerPosition = ground and (ground.Position + Vector3.new(0, standingHeight, 0)) or pelvis.Position
    capsule.CFrame = CFrame.lookAt(controllerPosition, controllerPosition + initialFacing.Unit, Vector3.yAxis)
    capsule.Parent = character

    -- Keep the pelvis target on its own unrotated anchored part. Parenting the
    -- target attachment to the turning controller capsule rotates its local
    -- offset and shifts the world-space 2/5 point during heading changes.
    local targetPart = Instance.new("Part")
    targetPart.Name = "MW_PelvisTarget"
    targetPart.Size = Vector3.new(0.2, 0.2, 0.2)
    targetPart.Transparency = 1
    targetPart.Anchored = true
    targetPart.CanCollide = false
    targetPart.CanTouch = false
    targetPart.CanQuery = false
    targetPart.Massless = true
    targetPart.CFrame = CFrame.new(controllerPosition)
    targetPart.Parent = character

    local controllerAttachment = makeAttachment(targetPart, "MW_ControllerAttachment")
    local headingAttachment = makeAttachment(capsule, "MW_ControllerHeadingAttachment")
    local pelvisAttachment = makeAttachment(pelvis, "MW_PelvisTetherAttachment")

    local noCollision = {}
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part ~= capsule and part ~= targetPart then
            local pair = Instance.new("NoCollisionConstraint")
            pair.Name = "MW_ControllerNoCollision"
            pair.Part0 = capsule
            pair.Part1 = part
            pair.Parent = capsule
            table.insert(noCollision, pair)
        end
    end

    local heightSpring = Instance.new("VectorForce")
    heightSpring.Name = "MW_PelvisHeightSpring"
    heightSpring.Attachment0 = pelvisAttachment
    heightSpring.RelativeTo = Enum.ActuatorRelativeTo.World
    heightSpring.ApplyAtCenterOfMass = true
    heightSpring.Force = Vector3.zero
    heightSpring.Parent = pelvis

    local tether = Instance.new("AlignPosition")
    tether.Name = "MW_PelvisSoftTether"
    tether.Mode = Enum.PositionAlignmentMode.TwoAttachment
    tether.Attachment0 = pelvisAttachment
    tether.Attachment1 = controllerAttachment
    tether.ApplyAtCenterOfMass = true
    tether.RigidityEnabled = false
    tether.Responsiveness = TETHER_RESPONSIVENESS
    tether.MaxForce = TETHER_MAX_FORCE
    tether.MaxVelocity = 80
    tether.Parent = pelvis

    local orientation = Instance.new("AlignOrientation")
    orientation.Name = "MW_PelvisSoftOrientation"
    orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
    orientation.Attachment0 = pelvisAttachment
    orientation.CFrame = capsule.CFrame.Rotation
    orientation.RigidityEnabled = false
    orientation.Responsiveness = UPRIGHT_RESPONSIVENESS
    orientation.MaxTorque = UPRIGHT_MAX_TORQUE
    orientation.MaxAngularVelocity = 20
    orientation.Parent = pelvis

    local heading = Instance.new("AlignOrientation")
    heading.Name = "MW_ControllerHeading"
    heading.Mode = Enum.OrientationAlignmentMode.OneAttachment
    heading.Attachment0 = headingAttachment
    heading.RigidityEnabled = false
    heading.Responsiveness = TURN_RESPONSIVENESS
    heading.MaxTorque = 90000
    heading.MaxAngularVelocity = 32
    heading.CFrame = CFrame.lookAt(Vector3.zero, initialFacing.Unit, Vector3.yAxis)
    heading.Parent = capsule


    return {
        capsule = capsule,
        targetPart = targetPart,
        attachment = controllerAttachment,
        headingAttachment = headingAttachment,
        tether = tether,
        heightSpring = heightSpring,
        orientation = orientation,
        heading = heading,
        noCollision = noCollision,
    }
end

local function isGrounded(character, part)
    if not part or not part.Parent then return false end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}
    return workspace:Raycast(part.Position, Vector3.new(0, -6.0, 0), params) ~= nil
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

    local controller = createPelvisController(character, pelvis)
    local initialFacing = Vector3.new(
        controller.capsule.CFrame.LookVector.X, 0, controller.capsule.CFrame.LookVector.Z)
    local upperTorso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
    local head = character:FindFirstChild("Head")
    local headLook = createHeadLookController(head)
    local torsoStabilizer = createSoftBodyStabilizer(
        upperTorso, "MW_SoftTorsoSway")
    if initialFacing.Magnitude < 0.01 then initialFacing = Vector3.new(0, 0, -1) end
    local initialHeadingFrame = CFrame.lookAt(Vector3.zero, initialFacing.Unit, Vector3.yAxis)
    controller.heading.CFrame = initialHeadingFrame
    controller.orientation.CFrame = initialHeadingFrame
    if torsoStabilizer then
        torsoStabilizer.spring.CFrame = initialHeadingFrame.Rotation
        torsoStabilizer.spring.RigidityEnabled = true
    end
    local state = {
        character = character,
        pelvis = pelvis,
        humanoid = humanoid,
        controller = controller,
        torsoStabilizer = torsoStabilizer,
        headLook = headLook,
        lookDirection = initialFacing.Unit,
        facing = initialFacing.Unit,
        targetFacing = initialFacing.Unit,
        inputMagnitude = 0,
        direction = Vector3.zero,
        pelvisTargetPosition = controller.targetPart.Position,
        feet = {
            createFootActuator(character, character:FindFirstChild("LeftFoot"), "Left"),
            createFootActuator(character, character:FindFirstChild("RightFoot"), "Right"),
        },
        legs = {
            createLegPoseActuator(character:FindFirstChild("LeftUpperLeg"), "Left", "Upper"),
            createLegPoseActuator(character:FindFirstChild("LeftLowerLeg"), "Left", "Lower"),
            createLegPoseActuator(character:FindFirstChild("RightUpperLeg"), "Right", "Upper"),
            createLegPoseActuator(character:FindFirstChild("RightLowerLeg"), "Right", "Lower"),
        },
        nextFoot = 1,
        nextStep = os.clock() + 0.15,
        stepCount = 0,
        stepImpulseCount = 0,
        stepAttempts = 0,
        stepGroundMisses = 0,
        maxObservedFootLift = 0,
        gaitEpoch = os.clock(),
        leanStartTime = os.clock() + 0.75,
        maxTorsoSwayDegrees = 0,
        lastGroundedAt = os.clock(),
        jumpInProgress = false,
        fracturedBones = {},
        fullFloppy = false,
        previousHorizontalVelocity = Vector3.zero,
        totalMass = 0,
    }
    if not state.feet[1] or not state.feet[2]
        or not state.legs[1] or not state.legs[2] or not state.legs[3] or not state.legs[4] then
        for _, foot in ipairs(state.feet) do
            if foot then foot.align:Destroy(); foot.attachment:Destroy() end
        end
        for _, leg in ipairs(state.legs) do
            if leg then
                leg.align:Destroy()
                leg.attachment:Destroy()
            end
        end
        if torsoStabilizer then torsoStabilizer.spring:Destroy(); torsoStabilizer.attachment:Destroy() end
        controller.orientation:Destroy(); controller.heading:Destroy()
        controller.tether:Destroy(); controller.attachment:Destroy(); controller.capsule:Destroy()
        return false
    end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then state.totalMass += part:GetMass() end
    end
    local initialRight = initialFacing.Unit:Cross(Vector3.yAxis).Unit
    for _, foot in ipairs(state.feet) do
        local side = foot.side == "Left" and -1 or 1
        local stancePoint = controller.capsule.Position + initialFacing.Unit * 0.2 + initialRight * side * STEP_STANCE_WIDTH
        local hit = findGround(character, stancePoint)
        local plantedPosition = hit
            and (hit.Position + Vector3.new(0, math.max(0.04, foot.part.Size.Y * 0.5 + 0.02), 0))
            or foot.part.Position
        foot.part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 2.0, 0, 1, 1)
        foot.align.Position = plantedPosition
        foot.align.RigidityEnabled = true
        foot.align.Enabled = true
        foot.planted = true
        foot.stepping = false
        foot.initialPlanting = true
        foot.plantStarted = os.clock()
        foot.finish = plantedPosition
        foot.groundName = hit and hit.Instance.Name or "no-ground-hit"
        foot.groundY = hit and hit.Position.Y or -999
    end
    activeStates[character] = state
    character:SetAttribute("MadWheelRagdollMode", "active")
    humanoid.AutoRotate = false

    state.connection = RunService.Heartbeat:Connect(function(deltaTime)
        if not character.Parent or humanoid.Health <= 0 or not pelvis.Parent
            or not controller.capsule.Parent then
            ActiveRagdollController.Stop(character)
            return
        end

        local now = os.clock()
        if state.inputMagnitude > 0.035 then
            local turnAlpha = 1 - math.exp(-INPUT_TURN_RESPONSIVENESS * math.min(deltaTime, 0.05))
            local turned = state.facing:Lerp(state.targetFacing, turnAlpha)
            if turned.Magnitude > 0.001 then state.facing = turned.Unit end
            state.direction = state.facing * state.inputMagnitude
        else
            state.direction = Vector3.zero
        end
        local root = controller.capsule
        if head and head.Parent then
            head.AssemblyAngularVelocity *= math.exp(-10.0 * math.min(deltaTime, 0.05))
            if state.headLook then
                state.headLook.align.CFrame = CFrame.lookAt(Vector3.zero, state.lookDirection, Vector3.yAxis).Rotation
            end
        end
        -- Arms and hands are intentionally untouched: their AJU joints and
        -- weapon contacts must generate the swing through passive inertia.
        if state.jumpRecoveryPending and not state.jumpHasLeftGround then
            local launchHeight = state.jumpStartY or root.Position.Y
            if root.Position.Y >= launchHeight + 0.8 or root.AssemblyLinearVelocity.Y >= 4 then
                state.jumpHasLeftGround = true
            end
        end
        recoverFootPlantAfterJump(state, now)
        if not state.jumpRecoveryPending then
            updateFootSteps(state, now)
        else
            -- Apply equal angular acceleration to the torso and leg assemblies.
            -- The shoulders/arms are excluded so weapons keep passive inertia.
            local airInput = state.direction
            local airAxis = Vector3.new(airInput.Z, airInput.X * 0.55, -airInput.X)
            if airAxis.Magnitude > 0.05 then
                local impulse = airAxis.Unit * math.min(airAxis.Magnitude, 1)
                    * AIR_CONTROL_TORQUE * math.min(deltaTime, 0.05) * 60
                for _, name in ipairs({"LowerTorso", "UpperTorso",
                    "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"}) do
                    local segment = character:FindFirstChild(name)
                    if segment and segment:IsA("BasePart") and not state.fracturedBones[name] then
                        segment:ApplyAngularImpulse(impulse * segment.AssemblyMass)
                    end
                end
            end
        end
        if state.inputMagnitude > 0.035 and not state.jumpRecoveryPending then
            -- Drive the hidden physical controller directly so touch input is felt
            -- immediately; alternating foot plants remain responsible for gait visuals.
            local velocity = root.AssemblyLinearVelocity
            local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
            local targetVelocity = state.direction * INPUT_WALK_SPEED
            local velocityDelta = targetVelocity - horizontal
            local targetDirection = targetVelocity.Magnitude > 0.05 and targetVelocity.Unit or Vector3.zero
            local reversing = horizontal.Magnitude > 1.0
                and targetDirection.Magnitude > 0.05
                and horizontal.Unit:Dot(targetDirection) < -0.2
            local acceleration = reversing and INPUT_BRAKE_ACCELERATION or INPUT_ACCELERATION
            -- Limit acceleration instead of snapping velocity to the new joystick
            -- direction. Reversals first bleed existing momentum, then build speed
            -- the other way; lateral changes retain a smaller physical carry-over.
            local maxDelta = acceleration * math.min(deltaTime, 0.05)
            local lateralDelta = INPUT_LATERAL_ACCELERATION * math.min(deltaTime, 0.05)
            local forwardDelta = velocityDelta
            if targetDirection.Magnitude > 0.05 then
                local along = velocityDelta:Dot(targetDirection)
                local forward = targetDirection * along
                local lateral = velocityDelta - forward
                if forward.Magnitude > maxDelta then forward = forward.Unit * maxDelta end
                if lateral.Magnitude > lateralDelta then lateral = lateral.Unit * lateralDelta end
                velocityDelta = forward + lateral
            elseif velocityDelta.Magnitude > maxDelta then
                velocityDelta = velocityDelta.Unit * maxDelta
            end
            local driven = horizontal + velocityDelta
            root.AssemblyLinearVelocity = Vector3.new(driven.X, velocity.Y, driven.Z)
        elseif state.inputMagnitude <= 0.035 then
            local velocity = root.AssemblyLinearVelocity
            local brake = math.exp(-NEUTRAL_BRAKE_RESPONSE * math.min(deltaTime, 0.05))
            local horizontalVelocity = Vector3.new(velocity.X, 0, velocity.Z) * brake
            if state.jumpRecoveryPending and isGrounded(character, root)
                and horizontalVelocity.Magnitude < JUMP_LANDING_HORIZONTAL_SPEED then
                horizontalVelocity = Vector3.zero
            end
            root.AssemblyLinearVelocity = Vector3.new(horizontalVelocity.X, velocity.Y, horizontalVelocity.Z)
            local pelvisVelocity = pelvis.AssemblyLinearVelocity
            pelvis.AssemblyLinearVelocity = Vector3.new(
                pelvisVelocity.X * brake, pelvisVelocity.Y, pelvisVelocity.Z * brake)
        end
        local groundedFootCount = 0
        for _, foot in ipairs(state.feet) do
            if isFootGrounded(character, foot.part) then groundedFootCount += 1 end
        end
        if isGrounded(character, root) then state.lastGroundedAt = now end
        local heightError = root.Position.Y - pelvis.Position.Y
        local heightAcceleration = math.clamp(
            heightError * 1600 - pelvis.AssemblyLinearVelocity.Y * 80,
            -workspace.Gravity, 3000)
        controller.heightSpring.Force = now > (state.heightSpringDisabledUntil or 0)
            and Vector3.new(0, pelvis.AssemblyMass * (workspace.Gravity + heightAcceleration), 0)
            or Vector3.zero
        local velocity = root.AssemblyLinearVelocity
        local horizontal = Vector3.new(velocity.X, 0, velocity.Z)

        local safeDelta = math.max(math.min(deltaTime, 0.05), 1 / 240)
        local horizontalAcceleration = (horizontal - state.previousHorizontalVelocity) / safeDelta
        state.previousHorizontalVelocity = horizontal

        local facing = state.facing
        local headingFrame = CFrame.lookAt(Vector3.zero, facing, Vector3.yAxis)
        controller.heading.CFrame = headingFrame
        controller.orientation.CFrame = headingFrame
        -- Recompute the pelvis target after heading rotation so the attachment's
        -- local offset remains aligned with the current world-space foot span.
        updatePelvisTetherTarget(state, deltaTime)
        if state.torsoStabilizer and upperTorso then
            local accelerationLean = now >= state.leanStartTime
                and -horizontalAcceleration * TORSO_ACCEL_LEAN_SCALE or Vector3.zero
            local neutralLean = -facing * math.tan(math.rad(7))
            -- A small opposing lean follows the commanded travel direction;
            -- acceleration and momentum add the true inertial component.
            local movementLean = state.direction.Magnitude > 0.035
                and -state.direction.Unit * math.tan(math.rad(8)) or Vector3.zero
            local desiredLean = accelerationLean + neutralLean + movementLean
            local maxLeanSlope = math.tan(TORSO_MAX_LEAN)
            if desiredLean.Magnitude > maxLeanSlope then
                desiredLean = desiredLean.Unit * maxLeanSlope
            end
            local desiredUp = (Vector3.yAxis + desiredLean).Unit
            local currentUp = upperTorso.CFrame.UpVector
            local observedTilt = math.deg(math.acos(math.clamp(
                currentUp:Dot(Vector3.yAxis), -1, 1)))
            state.maxTorsoSwayDegrees = math.max(state.maxTorsoSwayDegrees or 0, observedTilt)
            -- Engage a temporary physical hard stop before the torso can roll
            -- beyond the 60-degree envelope; release with hysteresis for sway.
            if observedTilt > math.deg(TORSO_HARD_LIMIT) then
                state.torsoStabilizer.spring.RigidityEnabled = true
            elseif observedTilt < 34 then
                state.torsoStabilizer.spring.RigidityEnabled = false
            end
            -- Build the target basis directly from the desired world-space up
            -- vector. Euler pitch/roll signs depend on the current heading and
            -- can invert lateral lean after a turn; this basis preserves the
            -- commanded counter-lean for every joystick direction.
            local desiredUp = (Vector3.yAxis + desiredLean).Unit
            local targetRight = facing:Cross(desiredUp).Unit
            local targetBack = targetRight:Cross(desiredUp).Unit
            local targetFrame = CFrame.fromMatrix(
                Vector3.zero, targetRight, desiredUp, targetBack)
            state.torsoStabilizer.spring.CFrame = targetFrame.Rotation

            -- Apply a bounded physical counter-lean impulse directly to the
            -- torso assembly. AlignOrientation supplies the compliant pose
            -- target; this inertial term ensures the articulated torso follows
            -- lateral gait input instead of remaining upright behind the waist
            -- socket when the spring solver is underpowered.
            local currentUp = upperTorso.CFrame.UpVector
            local tiltAxis = desiredUp:Cross(currentUp)
            local tiltError = math.acos(math.clamp(currentUp:Dot(desiredUp), -1, 1))
            if tiltAxis.Magnitude > 0.001 and tiltError > math.rad(1) then
                local axis = tiltAxis.Unit
                local angularAlongAxis = upperTorso.AssemblyAngularVelocity:Dot(axis)
                local angularAcceleration = math.clamp(
                    tiltError * 65 - angularAlongAxis * 24, -28, 28)
                upperTorso:ApplyAngularImpulse(
                    axis * upperTorso.AssemblyMass * angularAcceleration * safeDelta * 0.45)
            end
        end
        for _, leg in ipairs(state.legs) do
            local foot = leg.side == "Left" and state.feet[1] or state.feet[2]
            local swing = foot.stepping and math.sin((foot.stepAlpha or 0) * math.pi) or 0
            local travelSign = state.direction.Magnitude > 0.035
                and (state.direction:Dot(facing) >= 0 and 1 or -1) or 1
            local sideSign = leg.side == "Left" and -1 or 1
            local stanceSplay = leg.segment == "Upper" and sideSign * HIP_STANCE_SPLAY or 0
            -- The thigh swings first; the shin folds relative to the thigh
            -- during swing, then extends as the foot approaches its landing.
            local upperSwing = -swing * math.rad(32) * travelSign
            local kneeFlex = leg.segment == "Lower" and swing * KNEE_FLEX_ANGLE * travelSign or 0
            leg.align.CFrame = headingFrame * CFrame.Angles(
                upperSwing + kneeFlex, 0, stanceSplay)
        end
        local observedKneeFlex = 0
        for _, leg in ipairs(state.legs) do
            if leg.segment == "Lower" then
                local foot = leg.side == "Left" and state.feet[1] or state.feet[2]
                local swing = foot.stepping and math.sin((foot.stepAlpha or 0) * math.pi) or 0
                observedKneeFlex = math.max(observedKneeFlex, math.deg(swing * KNEE_FLEX_ANGLE))
            end
        end
        state.maxKneeFlexDegrees = math.max(state.maxKneeFlexDegrees or 0, observedKneeFlex)
        character:SetAttribute("MadWheelMaxKneeFlexDegrees", state.maxKneeFlexDegrees)

        character:SetAttribute("MadWheelActiveDriveForce", 0)
        character:SetAttribute("MadWheelStepImpulseSpeed", STEP_IMPULSE_SPEED)
        character:SetAttribute("MadWheelStepImpulseCount", state.stepImpulseCount)
        character:SetAttribute("MadWheelFootGroundedCount", groundedFootCount)
        character:SetAttribute("MadWheelFootStepCount", state.stepCount)
        character:SetAttribute("MadWheelStepAttempts", state.stepAttempts)
        character:SetAttribute("MadWheelStepGroundMisses", state.stepGroundMisses)
        character:SetAttribute("MadWheelMaxObservedFootLift", state.maxObservedFootLift)
        character:SetAttribute("MadWheelLeftFootGroundName", state.feet[1].groundName or "none")
        character:SetAttribute("MadWheelRightFootGroundName", state.feet[2].groundName or "none")
        character:SetAttribute("MadWheelLeftFootGroundY", state.feet[1].groundY or -999)
        character:SetAttribute("MadWheelRightFootGroundY", state.feet[2].groundY or -999)
        character:SetAttribute("MadWheelPlantedFeet", (state.feet[1].planted and 1 or 0) + (state.feet[2].planted and 1 or 0))
        local torsoLean = upperTorso and math.deg(math.asin(math.clamp(
            -upperTorso.CFrame.LookVector:Dot(Vector3.yAxis), -1, 1))) or 0
        character:SetAttribute("MadWheelTorsoLean", math.rad(torsoLean))
        character:SetAttribute("MadWheelTorsoSwayPeakDegrees", state.maxTorsoSwayDegrees)
        character:SetAttribute("MadWheelTorsoForwardLeanDegrees", torsoLean)
        character:SetAttribute("MadWheelTorsoSpringTorque", state.torsoStabilizer and state.torsoStabilizer.spring.MaxTorque or 0)
        character:SetAttribute("MadWheelHeadAngularSpeed", head and head.AssemblyAngularVelocity.Magnitude or 0)
        character:SetAttribute("MadWheelControllerGrounded", isGrounded(character, pelvis))
    end)

    return true
end

function ActiveRagdollController.SetMoveDirection(character, direction)
    local state = activeStates[character]
    if not state or typeof(direction) ~= "Vector3" then return false end
    local flat = Vector3.new(direction.X, 0, direction.Z)
    if state.direction.Magnitude <= 0.035 and flat.Magnitude > 0.035 then
        -- Measure the 45-degree envelope over active gait, after the initial
        -- spawn-to-upright settling phase has already been verified.
        state.maxTorsoSwayDegrees = 0
    end
    state.inputMagnitude = math.min(flat.Magnitude, 1)
    if flat.Magnitude > 0.035 then
        state.targetFacing = flat.Unit
    end
    if state.inputMagnitude <= 0.035 then
        state.direction = Vector3.zero
    end
    return true
end

function ActiveRagdollController.SetLookDirection(character, direction)
    local state = activeStates[character]
    if not state or typeof(direction) ~= "Vector3" then return false end
    local flat = Vector3.new(direction.X, 0, direction.Z)
    if flat.Magnitude <= 0.01 then return false end
    state.lookDirection = flat.Unit
    return true
end

function ActiveRagdollController.Jump(character)
    local state = activeStates[character]
    if not state or not character or not character.Parent then return false end
    local humanoid = state.humanoid
    if not humanoid or humanoid.Health <= 0 then return false end

    if state.jumpInProgress then return false end
    local now = os.clock()
    local grounded = isGrounded(character, state.controller.capsule)
    if not grounded then
        for _, foot in ipairs(state.feet) do
            if isFootGrounded(character, foot.part) then
                grounded = true
                break
            end
        end
    end
    if not grounded and now - (state.lastGroundedAt or 0) > 0.14 then return false end

    for _, foot in ipairs(state.feet) do
        foot.align.Enabled = false
        foot.stepping = false
        foot.initialPlanting = false
        foot.landingPending = false
        foot.planted = false
    end
    local controller = state.controller.capsule
    state.heightSpringDisabledUntil = now + 0.7
    state.jumpRecoveryPending = true
    state.jumpInProgress = true
    state.jumpHasLeftGround = false
    state.jumpStartY = controller.Position.Y
    state.jumpRecoveryStartedAt = now
    state.controller.orientation.Enabled = false
    if state.torsoStabilizer then state.torsoStabilizer.spring.Enabled = false end
    controller:ApplyImpulse(Vector3.new(0, controller.AssemblyMass * 54, 0))
    -- Launch the torso and legs together so the jump visibly rotates the
    -- articulated body instead of spinning only the pelvis. Arms stay passive.
    local flipAxis = state.facing:Cross(Vector3.yAxis)
    if flipAxis.Magnitude > 0.01 then
        for _, name in ipairs({"LowerTorso", "UpperTorso",
            "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"}) do
            local segment = character:FindFirstChild(name)
            if segment and segment:IsA("BasePart") and not state.fracturedBones[name] then
                segment:ApplyAngularImpulse(
                    flipAxis.Unit * segment.AssemblyMass * JUMP_LAUNCH_FLIP_IMPULSE)
            end
        end
    end
    state.lastGroundedAt = 0
    return true
end


function ActiveRagdollController.SetFullFloppy(character, enabled)
    local state = activeStates[character]
    if not state then return false end
    state.fullFloppy = enabled == true
    local active = not state.fullFloppy
    state.controller.tether.Enabled = active and not state.fracturedBones.LowerTorso
    state.controller.orientation.Enabled = active and not state.jumpRecoveryPending
        and not state.fracturedBones.LowerTorso
    state.controller.heading.Enabled = active
    state.controller.heightSpring.Enabled = active
    if state.torsoStabilizer then
        state.torsoStabilizer.spring.Enabled = active and not state.jumpRecoveryPending
            and not state.fracturedBones.UpperTorso and not state.fracturedBones.Torso
    end
    if state.headLook then state.headLook.align.Enabled = active and not state.fracturedBones.Head end
    for _, foot in ipairs(state.feet) do
        foot.align.Enabled = active and not state.fracturedBones[foot.part.Name]
            and (foot.planted or foot.stepping)
    end
    for _, leg in ipairs(state.legs) do
        if not state.fracturedBones[leg.part.Name] then
            leg.align.Enabled = active
        end
    end
    character:SetAttribute("MadWheelDebugFullFloppy", state.fullFloppy)
    return true
end

local function disconnectBrokenSegment(character, part)
    -- A fracture is a physical break, not just a damage flag. Disconnect every
    -- ragdoll joint touching the segment so it can no longer be carried or
    -- stabilized by the neighbouring body parts.
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BallSocketConstraint") then
            local a0, a1 = object.Attachment0, object.Attachment1
            if (a0 and a0.Parent == part) or (a1 and a1.Parent == part) then
                object.Enabled = false
            end
        elseif object:IsA("AnimationConstraint") then
            local a0, a1 = object.Attachment0, object.Attachment1
            if (a0 and a0.Parent == part) or (a1 and a1.Parent == part) then
                object.Enabled = false
                object.IsKinematic = false
                object.MaxForce = 0
                object.MaxTorque = 0
            end
        elseif object:IsA("Motor6D") and (object.Part0 == part or object.Part1 == part) then
            object:Destroy()
        elseif object:IsA("AlignPosition") or object:IsA("AlignOrientation") then
            local attachment = object.Attachment0
            if attachment and attachment.Parent == part then
                object.Enabled = false
            end
        end
    end
end

local FRACTURABLE_BONES = {
    LeftUpperArm = true, LeftLowerArm = true,
    RightUpperArm = true, RightLowerArm = true,
    LeftUpperLeg = true, LeftLowerLeg = true,
    RightUpperLeg = true, RightLowerLeg = true,
    Head = true, UpperTorso = true, LowerTorso = true, Torso = true,
}

function ActiveRagdollController.FractureBone(character, boneName)
    if not character or not character.Parent or type(boneName) ~= "string"
        or not FRACTURABLE_BONES[boneName] then return false end
    local state = activeStates[character]
    local part = character:FindFirstChild(boneName, true)
    if not part or not part:IsA("BasePart") then return false end
    if part:GetAttribute("MadWheelBoneBroken") or (state and state.fracturedBones[boneName]) then
        return false
    end
    if state then state.fracturedBones[boneName] = true end
    part:SetAttribute("MadWheelBoneBroken", true)
    character:SetAttribute("MadWheelBoneBroken_" .. boneName, true)

    disconnectBrokenSegment(character, part)

    if state then
        local brokenSide = boneName:match("^(Left)") or boneName:match("^(Right)")
        local brokenSegment = boneName:match("UpperLeg") and "Upper"
            or boneName:match("LowerLeg") and "Lower"
        for _, leg in ipairs(state.legs) do
            if leg.part == part or (brokenSide and brokenSegment == "Upper"
                and leg.side == brokenSide and leg.segment == "Lower") then
                leg.align.Enabled = false
            end
        end
        for _, foot in ipairs(state.feet) do
            if foot.part == part or (brokenSide and brokenSegment
                and foot.side == brokenSide) then
                foot.align.Enabled = false
            end
        end
    end

    if boneName == "Head" then
        character:SetAttribute("SkullFractured", true)
        if state and state.headLook then state.headLook.align.Enabled = false end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health > 0 then
            humanoid.Health = 0
        end
    elseif state and (boneName == "LowerTorso" or boneName == "UpperTorso" or boneName == "Torso") then
        if state.torsoStabilizer and state.torsoStabilizer.part == part then
            state.torsoStabilizer.spring.Enabled = false
        end
        if boneName == "LowerTorso" then
            state.controller.tether.Enabled = false
            state.controller.orientation.Enabled = false
        end
    end
    return true
end

function ActiveRagdollController.Stop(character, nextMode)
    local state = activeStates[character]
    if state then
        activeStates[character] = nil
        if state.connection then state.connection:Disconnect() end
        local controller = state.controller
        if controller then
            if state.headLook then
                state.headLook.align:Destroy()
                state.headLook.attachment:Destroy()
            end
            for _, foot in ipairs(state.feet or {}) do
                if foot.align then foot.align:Destroy() end
                if foot.attachment then foot.attachment:Destroy() end
            end
            for _, leg in ipairs(state.legs or {}) do
                if leg.align then leg.align:Destroy() end
                if leg.attachment then leg.attachment:Destroy() end
            end
            for _, stabilizer in ipairs({state.torsoStabilizer}) do
                if stabilizer then
                    stabilizer.spring:Destroy()
                    stabilizer.attachment:Destroy()
                end
            end
            if controller.orientation then controller.orientation:Destroy() end
            if controller.heading then controller.heading:Destroy() end
            if controller.tether then controller.tether:Destroy() end
            if controller.heightSpring then controller.heightSpring:Destroy() end
            if controller.attachment then controller.attachment:Destroy() end
            if controller.headingAttachment then controller.headingAttachment:Destroy() end
            if controller.targetPart then controller.targetPart:Destroy() end
            for _, pair in ipairs(controller.noCollision or {}) do
                if pair.Parent then pair:Destroy() end
            end
            if controller.capsule then controller.capsule:Destroy() end
        end
        local pelvisAttachment = state.pelvis:FindFirstChild("MW_PelvisTetherAttachment")
        if pelvisAttachment then pelvisAttachment:Destroy() end
    end
    if character and character.Parent and character:GetAttribute("MadWheelRagdoll") then
        character:SetAttribute("MadWheelRagdollMode", nextMode or "passive")
    end
    return state ~= nil
end

return ActiveRagdollController

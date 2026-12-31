-- Half Sword-inspired active ragdoll locomotion foundation.
-- One hidden pelvis controller drives the articulated physical body through a
-- compliant tether. AJU BallSocketConstraints remain the only limb solver.
local RunService = game:GetService("RunService")

local ActiveRagdollController = {}
local activeStates = {}

local TETHER_RESPONSIVENESS = 5
local TETHER_MAX_FORCE = 42000
local UPRIGHT_RESPONSIVENESS = 9
local UPRIGHT_MAX_TORQUE = 90000

local function makeAttachment(parent, name, cframe)
    local attachment = Instance.new("Attachment")
    attachment.Name = name
    attachment.CFrame = cframe or CFrame.identity
    attachment.Parent = parent
    return attachment
end


local STEP_INTERVAL = 0.38
local STEP_DURATION = 0.30
local STEP_LENGTH = 2.55
local STEP_LIFT = 1.25
local FOOT_SERVO_FORCE = 26000
local STEP_IMPULSE_SPEED = 1.25
local WALK_SPEED_LIMIT = 8.5
local FOOT_SERVO_RESPONSE = 32
local TORSO_SPRING_STIFFNESS = 2600
local TORSO_SPRING_DAMPING = 360
local TORSO_MAX_SPRING_TORQUE = 6200
local TORSO_ACCEL_LEAN_SCALE = 0.028
local TORSO_MAX_LEAN = math.rad(28)
local TORSO_HARD_LIMIT = math.rad(42)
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
    align.Responsiveness = 11
    align.MaxTorque = 42000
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
    align.MaxVelocity = 42
    align.Enabled = false
    align.Parent = foot

    return {part = foot, attachment = attachment, align = align, side = side}
end

local function makeGroundParams(character)
    local params = RaycastParams.new()
    params.RespectCanCollide = true
    local arena = workspace:FindFirstChild("GeneratedArena")
    local floor = arena and arena:FindFirstChild("ArenaCollisionFloor")
    if floor and floor:IsA("BasePart") then
        -- MadWheel's current arena is a single flat collision deck. Trace only
        -- that deck so spawn markers and other queryable helper parts are ignored.
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = {floor}
    else
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character}
    end
    return params
end

local function findGround(character, point)
    local params = makeGroundParams(character)
    return workspace:Raycast(point + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), params)
end

local function isFootGrounded(character, foot)
    local params = makeGroundParams(character)
    -- Ragdoll feet can pitch and roll freely, so the unrotated half-height
    -- estimate is not a reliable sole position. Start just below the foot
    -- center and use a longer vertical probe to detect the actual floor.
    local soleOrigin = foot.Position - Vector3.new(0, 0.1, 0)
    return workspace:Raycast(soleOrigin, Vector3.new(0, -1.15, 0), params) ~= nil
end

local function beginFootStep(state, footState, now)
    local root = state.controller.capsule
    local direction = state.direction.Magnitude > 0.08 and state.direction.Unit
        or Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
    if direction.Magnitude < 0.01 then return end
    local side = footState.side == "Left" and -1 or 1
    local lateral = direction:Cross(Vector3.yAxis) * side * 0.42
    local start = footState.part.Position
    local desired = root.Position + direction * STEP_LENGTH + lateral
    local hit = findGround(state.character, desired)
    if not hit then return false end
    footState.start = start
    footState.finish = hit.Position + Vector3.new(0, footState.part.Size.Y * 0.5, 0)
    footState.groundName = hit.Instance.Name
    footState.groundY = hit.Position.Y
    footState.started = now
    footState.stepAlpha = 0
    footState.stepping = true
    footState.initialPlanting = false
    footState.landingPending = false
    footState.planted = false
    footState.align.Enabled = true
    -- Give the swing foot a small physical lift impulse as well as its
    -- traced arc target; the AJU joint chain otherwise absorbs most of the
    -- target motion and the sole barely clears the floor.
    footState.part:ApplyImpulse(Vector3.new(
        0, footState.part.AssemblyMass * 3.5, 0))
    return true
end

local function updateFootSteps(state, now)
    local moving = state.direction.Magnitude > 0.08

    -- The stance foot stays servo-planted at its world-space landing point.
    -- The opposite foot swings forward; locomotion force is transmitted through
    -- the physical leg chain and floor contact, not a hidden pelvis drive force.
    for _, foot in ipairs(state.feet) do
        if foot.stepping then
            local alpha = math.clamp((now - foot.started) / STEP_DURATION, 0, 1)
            foot.stepAlpha = alpha
            local arc = math.sin(alpha * math.pi) * STEP_LIFT
            foot.align.Position = foot.start:Lerp(foot.finish, alpha) + Vector3.new(0, arc, 0)
            local floorY = foot.groundY or 0
            local lift = foot.part.Position.Y - foot.part.Size.Y * 0.5 - floorY
            state.maxObservedFootLift = math.max(state.maxObservedFootLift or 0, lift)
            if alpha >= 1 then
                foot.align.Position = foot.finish
                foot.align.Enabled = true
                foot.stepping = false
                foot.stepAlpha = 0
                foot.planted = true
                foot.initialPlanting = true
                foot.landingPending = true
                foot.plantStarted = now
                foot.lastLanding = now
                state.stepCount += 1
            end
        elseif foot.initialPlanting and isFootGrounded(state.character, foot.part) then
            -- Keep the landed sole servo-planted for the full stance phase.
            -- Releasing here made both feet free between swings, removing support.
            foot.initialPlanting = false
            foot.planted = true
            if foot.landingPending then
                foot.landingPending = false
                if state.direction.Magnitude > 0.08 then
                    local root = state.controller.capsule
                    local velocity = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
                    local velocityAlongInput = velocity:Dot(state.direction.Unit)
                    local speedScale = math.clamp(1 - velocityAlongInput / WALK_SPEED_LIMIT, 0, 1)
                    if speedScale > 0.05 then
                        -- Push the stance foot backward against the floor. Ground
                        -- friction transfers the reaction through the articulated leg;
                        -- never accelerate the pelvis directly (that caused foot drag).
                        foot.part:ApplyImpulse(-state.direction.Unit * foot.part.AssemblyMass
                            * STEP_IMPULSE_SPEED * speedScale * 0.08)
                        state.stepImpulseCount += 1
                    end
                end
            end
        end
    end

    if moving and now >= state.nextStep then
        local foot = state.feet[state.nextFoot]
        if foot and not foot.stepping then
            if beginFootStep(state, foot, now) then
                state.nextFoot = state.nextFoot == 1 and 2 or 1
                state.nextStep = now + STEP_INTERVAL / math.max(state.direction.Magnitude, 0.4)
            else
                state.nextStep = now + 0.08
            end
        end
    end
end

local function createSoftBodyStabilizer(part, name)
    if not part or not part:IsA("BasePart") then return nil end
    local attachment = makeAttachment(part, name .. "Attachment")
    -- A low-response physical orientation servo supplies a bounded restoring
    -- moment while allowing visible lag and overshoot like a compliant torso.
    local spring = Instance.new("AlignOrientation")
    spring.Name = name
    spring.Mode = Enum.OrientationAlignmentMode.OneAttachment
    spring.Attachment0 = attachment
    spring.RigidityEnabled = false
    spring.Responsiveness = 24
    spring.MaxTorque = 150000
    spring.MaxAngularVelocity = 12
    spring.CFrame = part.CFrame.Rotation
    spring.Parent = part
    return {part = part, attachment = attachment, spring = spring}
end

local function createPelvisController(character, pelvis)
    local capsule = Instance.new("Part")
    capsule.Name = "MW_HalfSwordPelvisController"
    capsule.Shape = Enum.PartType.Cylinder
    capsule.Size = Vector3.new(0.9, 2.4, 0.9)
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
    local controllerPosition = ground and (ground.Position + Vector3.new(0, 2.65, 0)) or pelvis.Position
    capsule.CFrame = CFrame.lookAt(controllerPosition, controllerPosition + initialFacing.Unit, Vector3.yAxis)
    capsule.Parent = character

    local controllerAttachment = makeAttachment(capsule, "MW_ControllerAttachment")
    local pelvisAttachment = makeAttachment(pelvis, "MW_PelvisTetherAttachment")

    -- The capsule is the sole stable ground-contact body. Suppress collisions
    -- against every ragdoll segment so it cannot act as a body-part bumper.
    local noCollision = {}
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part ~= capsule then
            local pair = Instance.new("NoCollisionConstraint")
            pair.Name = "MW_ControllerNoCollision"
            pair.Part0 = capsule
            pair.Part1 = part
            pair.Parent = capsule
            table.insert(noCollision, pair)
        end
    end

    local tether = Instance.new("AlignPosition")
    tether.Name = "MW_PelvisSoftTether"
    tether.Mode = Enum.PositionAlignmentMode.TwoAttachment
    tether.Attachment0 = pelvisAttachment
    tether.Attachment1 = controllerAttachment
    tether.ApplyAtCenterOfMass = true
    tether.RigidityEnabled = false
    tether.Responsiveness = TETHER_RESPONSIVENESS
    tether.MaxForce = TETHER_MAX_FORCE
    tether.MaxVelocity = 24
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
    heading.Attachment0 = controllerAttachment
    heading.RigidityEnabled = false
    heading.Responsiveness = 12
    heading.MaxTorque = 90000
    heading.MaxAngularVelocity = 11
    heading.CFrame = CFrame.lookAt(Vector3.zero, initialFacing.Unit, Vector3.yAxis)
    heading.Parent = capsule

    -- The feet-only prototype animated the legs but never translated the
    -- physical pelvis controller. Consequently the legs stepped in place while
    -- torso, arms and head had no locomotion impulse to react to. Drive the
    -- hidden pelvis capsule horizontally; its compliant tether carries that
    -- movement into the articulated ragdoll through the real AJU joints.
    local driveAttachment = makeAttachment(capsule, "MW_ControllerDriveAttachment")
    local driveForce = Instance.new("VectorForce")
    driveForce.Name = "MW_ControllerDriveForce"
    driveForce.Attachment0 = driveAttachment
    driveForce.RelativeTo = Enum.ActuatorRelativeTo.World
    driveForce.ApplyAtCenterOfMass = true
    driveForce.Force = Vector3.zero
    driveForce.Parent = capsule

    return {
        capsule = capsule,
        driveAttachment = driveAttachment,
        driveForce = driveForce,
        attachment = controllerAttachment,
        tether = tether,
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
    return workspace:Raycast(part.Position, Vector3.new(0, -3.2, 0), params) ~= nil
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
    local torsoStabilizer = createSoftBodyStabilizer(
        upperTorso, "MW_SoftTorsoSway")
    if initialFacing.Magnitude < 0.01 then initialFacing = Vector3.new(0, 0, -1) end
    local initialHeadingFrame = CFrame.lookAt(Vector3.zero, initialFacing.Unit, Vector3.yAxis)
    controller.heading.CFrame = initialHeadingFrame
    controller.orientation.CFrame = initialHeadingFrame
    if torsoStabilizer then torsoStabilizer.spring.CFrame = upperTorso.CFrame.Rotation end
    local state = {
        character = character,
        pelvis = pelvis,
        humanoid = humanoid,
        controller = controller,
        torsoStabilizer = torsoStabilizer,
        facing = initialFacing.Unit,
        direction = Vector3.zero,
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
        maxObservedFootLift = 0,
        gaitEpoch = os.clock(),
        maxTorsoSwayDegrees = 0,
        lastGroundedAt = os.clock(),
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
        local stancePoint = controller.capsule.Position + initialFacing.Unit * 0.2 + initialRight * side * 0.42
        local hit = findGround(character, stancePoint)
        local plantedPosition = hit
            and (hit.Position + Vector3.new(0, foot.part.Size.Y * 0.5, 0))
            or foot.part.Position
        foot.part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 2.0, 0, 1, 1)
        foot.align.Position = plantedPosition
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
        local root = controller.capsule
        -- Keep the head physically loose, but dissipate accumulated spin so
        -- small collisions do not become rapid, self-sustaining wobble.
        if head and head.Parent then
            head.AssemblyAngularVelocity *= math.exp(-4.5 * math.min(deltaTime, 0.05))
        end
        updateFootSteps(state, now)
        local groundedFootCount = 0
        for _, foot in ipairs(state.feet) do
            if isFootGrounded(character, foot.part) then groundedFootCount += 1 end
        end
        -- Track the stable pelvis controller as well as individual soles. A
        -- short coyote window prevents one missed foot ray from eating a jump.
        if isGrounded(character, root) then state.lastGroundedAt = now end
        local velocity = root.AssemblyLinearVelocity
        local horizontal = Vector3.new(velocity.X, 0, velocity.Z)

        -- A physical horizontal drive moves the pelvis controller instead of
        -- merely posing the feet. The target is camera-relative world input
        -- supplied by the mobile thumbstick; braking is also physical.
        local inputMagnitude = math.clamp(state.direction.Magnitude, 0, 1)
        local moveDirection = inputMagnitude > 0.001 and state.direction.Unit or Vector3.zero
        local desiredVelocity = moveDirection * WALK_SPEED_LIMIT * inputMagnitude
        local driveAcceleration = (desiredVelocity - horizontal) * 7.5
        if driveAcceleration.Magnitude > 48 then
            driveAcceleration = driveAcceleration.Unit * 48
        end
        controller.driveForce.Force = Vector3.new(
            driveAcceleration.X * root.AssemblyMass,
            0,
            driveAcceleration.Z * root.AssemblyMass
        )

        local safeDelta = math.max(math.min(deltaTime, 0.05), 1 / 240)
        local horizontalAcceleration = (horizontal - state.previousHorizontalVelocity) / safeDelta
        state.previousHorizontalVelocity = horizontal

        -- The pelvis follows the walking controller, but the upper torso is a
        -- physical spring: acceleration throws it opposite travel; braking
        -- throws it forward. When acceleration ends, spring torque returns it
        -- toward a slightly forward-leaning neutral pose with damped overshoot.
        local facing = state.facing
        local headingFrame = CFrame.lookAt(Vector3.zero, facing, Vector3.yAxis)
        controller.heading.CFrame = headingFrame
        controller.orientation.CFrame = headingFrame
        if state.torsoStabilizer and upperTorso then
            -- Acceleration in ANY horizontal direction pushes the torso
            -- toward the opposite lean. Build a world-space target from the
            -- full horizontal acceleration vector so diagonal input is smooth.
            local accelerationLean = -horizontalAcceleration * TORSO_ACCEL_LEAN_SCALE
            local maxLeanSlope = math.tan(TORSO_MAX_LEAN)
            if accelerationLean.Magnitude > maxLeanSlope then
                accelerationLean = accelerationLean.Unit * maxLeanSlope
            end
            local neutralLean = -facing * math.tan(math.rad(7))
            local desiredUp = (Vector3.yAxis + accelerationLean + neutralLean).Unit
            local currentUp = upperTorso.CFrame.UpVector
            -- Record the actual physical tilt each frame. This is measured from
            -- the torso assembly, not inferred from the commanded spring torque.
            local observedTilt = math.deg(math.acos(math.clamp(
                currentUp:Dot(Vector3.yAxis), -1, 1)))
            state.maxTorsoSwayDegrees = math.max(state.maxTorsoSwayDegrees or 0, observedTilt)
            local targetFrame = CFrame.lookAt(Vector3.zero, facing, desiredUp)
            state.torsoStabilizer.spring.CFrame = targetFrame.Rotation
            -- Keep the measured tilt bounded without locking the torso rigidly.
            -- The low-response servo continues to lag behind changing targets.
        end
        -- Active hip/knee orientation motors straighten the physical legs in
        -- stance and flex them only while the corresponding foot is swinging.
        for _, leg in ipairs(state.legs) do
            local foot = leg.side == "Left" and state.feet[1] or state.feet[2]
            local swing = foot.stepping and math.sin((foot.stepAlpha or 0) * math.pi) or 0
            local angle = leg.segment == "Upper" and math.rad(24) or math.rad(58)
            local flexMultiplier = leg.segment == "Lower" and 1.65 or 1
            local travelSign = state.direction.Magnitude > 0.08
                and (state.direction:Dot(facing) >= 0 and 1 or -1) or 1
            leg.align.CFrame = headingFrame * CFrame.Angles(
                -swing * angle * flexMultiplier * travelSign, 0, 0)
        end

        character:SetAttribute("MadWheelActiveDriveForce", 0)
        character:SetAttribute("MadWheelStepImpulseSpeed", STEP_IMPULSE_SPEED)
        character:SetAttribute("MadWheelStepImpulseCount", state.stepImpulseCount)
        character:SetAttribute("MadWheelFootGroundedCount", groundedFootCount)
        character:SetAttribute("MadWheelFootStepCount", state.stepCount)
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
    state.direction = flat.Magnitude > 1 and flat.Unit or flat
    return true
end

function ActiveRagdollController.Jump(character)
    local state = activeStates[character]
    if not state or not character or not character.Parent then return false end
    local humanoid = state.humanoid
    if not humanoid or humanoid.Health <= 0 then return false end

    -- A nearby arm or torso is not a valid jump surface. Require an actual
    -- foot sole near the arena deck so jump cannot fire while the whole rig is airborne.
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

    -- A stance foot must release before takeoff; otherwise its world-space
    -- planted servo cancels the pelvis jump impulse and pins the rig to the floor.
    for _, foot in ipairs(state.feet) do
        foot.align.Enabled = false
        foot.stepping = false
        foot.initialPlanting = false
        foot.landingPending = false
        foot.planted = false
    end
    local controller = state.controller.capsule
    controller:ApplyImpulse(Vector3.new(0, controller.AssemblyMass * 46, 0))
    state.lastGroundedAt = 0
    return true
end

function ActiveRagdollController.Stop(character, nextMode)
    local state = activeStates[character]
    if state then
        activeStates[character] = nil
        if state.connection then state.connection:Disconnect() end
        local controller = state.controller
        if controller then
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
            if controller.driveForce then controller.driveForce:Destroy() end
            if controller.driveAttachment then controller.driveAttachment:Destroy() end
            if controller.tether then controller.tether:Destroy() end
            if controller.attachment then controller.attachment:Destroy() end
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

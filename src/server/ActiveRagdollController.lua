-- Half Sword-inspired active ragdoll locomotion foundation.
-- One hidden pelvis controller drives the articulated physical body through a
-- compliant tether. AJU BallSocketConstraints remain the only limb solver.
local RunService = game:GetService("RunService")

local ActiveRagdollController = {}
local activeStates = {}

local TETHER_RESPONSIVENESS = 7
local TETHER_MAX_FORCE = 42000
local UPRIGHT_RESPONSIVENESS = 24
local UPRIGHT_MAX_TORQUE = 320000

local function makeAttachment(parent, name, cframe)
    local attachment = Instance.new("Attachment")
    attachment.Name = name
    attachment.CFrame = cframe or CFrame.identity
    attachment.Parent = parent
    return attachment
end


local STEP_INTERVAL = 0.42
local STEP_DURATION = 0.30
local STEP_LENGTH = 1.55
local STEP_LIFT = 0.72
local FOOT_SERVO_FORCE = 18000
local FOOT_PUSH_FORCE = 600
local FOOT_DOWN_FORCE = 250
local LEG_THRUST_FORCE = 220
local WALK_SPEED_LIMIT = 6
local FOOT_SERVO_RESPONSE = 30

local function createLegPoseActuator(part, side, segment)
    if not part or not part:IsA("BasePart") then return nil end
    local attachment = makeAttachment(part, "MW_" .. side .. segment .. "PoseAttachment")
    local align = Instance.new("AlignOrientation")
    align.Name = "MW_" .. side .. segment .. "Pose"
    align.Mode = Enum.OrientationAlignmentMode.OneAttachment
    align.Attachment0 = attachment
    align.RigidityEnabled = false
    align.Responsiveness = 16
    align.MaxTorque = 70000
    align.MaxAngularVelocity = 20
    align.CFrame = CFrame.identity
    align.Parent = part
    local drive = nil
    if segment == "Upper" then
        drive = Instance.new("VectorForce")
        drive.Name = "MW_" .. side .. "UpperHipDrive"
        drive.Attachment0 = attachment
        drive.RelativeTo = Enum.ActuatorRelativeTo.World
        drive.ApplyAtCenterOfMass = true
        drive.Force = Vector3.zero
        drive.Parent = part
    end
    return {part = part, attachment = attachment, align = align, drive = drive, side = side, segment = segment}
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
    align.MaxVelocity = 30
    align.Enabled = false
    align.Parent = foot

    local drive = Instance.new("VectorForce")
    drive.Name = "MW_" .. side .. "FootGroundPush"
    drive.Attachment0 = attachment
    drive.RelativeTo = Enum.ActuatorRelativeTo.World
    drive.ApplyAtCenterOfMass = true
    drive.Force = Vector3.zero
    drive.Parent = foot

    return {part = foot, attachment = attachment, align = align, drive = drive, side = side}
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
    local soleOrigin = foot.Position - Vector3.new(0, foot.Size.Y * 0.5, 0)
        + Vector3.new(0, 0.12, 0)
    return workspace:Raycast(soleOrigin, Vector3.new(0, -0.25, 0), params) ~= nil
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
    footState.planted = false
    footState.align.Enabled = true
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
            if alpha >= 1 then
                foot.align.Position = foot.finish
                foot.align.Enabled = false
                foot.stepping = false
                foot.stepAlpha = 0
                foot.planted = true
                foot.lastLanding = now
                state.stepCount += 1
            end
        elseif foot.initialPlanting and isFootGrounded(state.character, foot.part) then
            -- Release the foot only after the sole reaches the collidable floor.
            -- A world-locked servo before contact can cancel ground-reaction force.
            foot.align.Enabled = false
            foot.initialPlanting = false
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
    orientation.Mode = Enum.OrientationAlignmentMode.TwoAttachment
    orientation.Attachment0 = pelvisAttachment
    orientation.Attachment1 = controllerAttachment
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
    heading.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis)
    heading.Parent = capsule

    return {
        capsule = capsule,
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
    if initialFacing.Magnitude < 0.01 then initialFacing = Vector3.new(0, 0, -1) end
    local state = {
        character = character,
        pelvis = pelvis,
        humanoid = humanoid,
        controller = controller,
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
    }
    if not state.feet[1] or not state.feet[2]
        or not state.legs[1] or not state.legs[2] or not state.legs[3] or not state.legs[4] then
        for _, foot in ipairs(state.feet) do
            if foot then foot.drive:Destroy(); foot.align:Destroy(); foot.attachment:Destroy() end
        end
        for _, leg in ipairs(state.legs) do
            if leg then
                if leg.drive then leg.drive:Destroy() end
                leg.align:Destroy()
                leg.attachment:Destroy()
            end
        end
        controller.orientation:Destroy(); controller.heading:Destroy()
        controller.tether:Destroy(); controller.attachment:Destroy(); controller.capsule:Destroy()
        return false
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
        foot.drive.Force = Vector3.zero
    end
    activeStates[character] = state
    character:SetAttribute("MadWheelRagdollMode", "active")
    humanoid.AutoRotate = false

    state.connection = RunService.Heartbeat:Connect(function()
        if not character.Parent or humanoid.Health <= 0 or not pelvis.Parent
            or not controller.capsule.Parent then
            ActiveRagdollController.Stop(character)
            return
        end

        local root = controller.capsule
        updateFootSteps(state, os.clock())
        local moving = state.direction.Magnitude > 0.08
        local groundedFootCount = 0
        local appliedFootForce = 0
        local velocityAlongInput = root.AssemblyLinearVelocity:Dot(state.direction.Unit)
        local speedScale = math.clamp(1 - velocityAlongInput / WALK_SPEED_LIMIT, 0, 1)
        for _, foot in ipairs(state.feet) do
            local grounded = isFootGrounded(character, foot.part)
            if grounded then groundedFootCount += 1 end
            if moving and not foot.stepping and grounded then
                -- Drive backward into the floor and add stance load. Floor
                -- friction reacts forward through the leg chain to move the body.
                foot.drive.Force = -state.direction.Unit * FOOT_PUSH_FORCE
                    * state.direction.Magnitude * speedScale
                    + Vector3.new(0, -FOOT_DOWN_FORCE * state.direction.Magnitude, 0)
            else
                foot.drive.Force = Vector3.zero
            end
            appliedFootForce += foot.drive.Force.Magnitude
        end
        local appliedHipForce = 0
        for _, leg in ipairs(state.legs) do
            if leg.segment == "Upper" and leg.drive then
                local foot = leg.side == "Left" and state.feet[1] or state.feet[2]
                if moving and not foot.stepping and isFootGrounded(character, foot.part) then
                    -- The upper-leg actuator supplies the active muscle reaction
                    -- through the hip socket while the opposite leg swings.
                    leg.drive.Force = -state.direction.Unit * LEG_THRUST_FORCE * state.direction.Magnitude
                else
                    leg.drive.Force = Vector3.zero
                end
                appliedHipForce += leg.drive.Force.Magnitude
            end
        end
        local velocity = root.AssemblyLinearVelocity
        local horizontal = Vector3.new(velocity.X, 0, velocity.Z)

        local facing = state.direction.Magnitude > 0.08
            and state.direction.Unit
            or Vector3.new(pelvis.CFrame.LookVector.X, 0, pelvis.CFrame.LookVector.Z)
        if facing.Magnitude < 0.01 then facing = Vector3.new(0, 0, -1) end
        local right = facing.Unit:Cross(Vector3.yAxis).Unit
        local leanPitch = math.clamp(-horizontal:Dot(facing.Unit) * 0.025, -0.16, 0.16)
        local leanRoll = math.clamp(horizontal:Dot(right) * 0.025, -0.16, 0.16)
        local gaitSway = state.direction.Magnitude > 0.08
            and math.sin(os.clock() * (math.pi * 2 / STEP_INTERVAL)) * math.rad(2.5)
            or 0
        local headingFrame = CFrame.lookAt(Vector3.zero, facing.Unit, Vector3.yAxis)
        controller.heading.CFrame = headingFrame * CFrame.Angles(leanPitch, 0, leanRoll + gaitSway)

        -- Active hip/knee orientation motors straighten the physical legs in
        -- stance and flex them only while the corresponding foot is swinging.
        for _, leg in ipairs(state.legs) do
            local foot = leg.side == "Left" and state.feet[1] or state.feet[2]
            local swing = foot.stepping and math.sin((foot.stepAlpha or 0) * math.pi) or 0
            local angle = leg.segment == "Upper" and math.rad(16) or math.rad(42)
            leg.align.CFrame = headingFrame * CFrame.Angles(-swing * angle, 0, 0)
        end

        character:SetAttribute("MadWheelActiveDriveForce", 0)
        character:SetAttribute("MadWheelLegPropulsionForce", FOOT_PUSH_FORCE)
        character:SetAttribute("MadWheelFootDriveForce", appliedFootForce)
        character:SetAttribute("MadWheelHipDriveForce", appliedHipForce)
        character:SetAttribute("MadWheelFootGroundedCount", groundedFootCount)
        character:SetAttribute("MadWheelFootStepCount", state.stepCount)
        character:SetAttribute("MadWheelLeftFootGroundName", state.feet[1].groundName or "none")
        character:SetAttribute("MadWheelRightFootGroundName", state.feet[2].groundName or "none")
        character:SetAttribute("MadWheelLeftFootGroundY", state.feet[1].groundY or -999)
        character:SetAttribute("MadWheelRightFootGroundY", state.feet[2].groundY or -999)
        character:SetAttribute("MadWheelPlantedFeet", (state.feet[1].planted and 1 or 0) + (state.feet[2].planted and 1 or 0))
        character:SetAttribute("MadWheelTorsoLean", math.sqrt(leanPitch * leanPitch + leanRoll * leanRoll))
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

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}
    local grounded = false
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide
            and not part:FindFirstAncestorOfClass("Accessory")
            and workspace:Raycast(part.Position, Vector3.new(0, -2.5, 0), params) then
            grounded = true
            break
        end
    end
    if not grounded then return false end

    local controller = state.controller.capsule
    controller:ApplyImpulse(Vector3.new(0, controller.AssemblyMass * 38, 0))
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
                if foot.drive then foot.drive:Destroy() end
                if foot.align then foot.align:Destroy() end
                if foot.attachment then foot.attachment:Destroy() end
            end
            for _, leg in ipairs(state.legs or {}) do
                if leg.drive then leg.drive:Destroy() end
                if leg.align then leg.align:Destroy() end
                if leg.attachment then leg.attachment:Destroy() end
            end
            if controller.orientation then controller.orientation:Destroy() end
            if controller.heading then controller.heading:Destroy() end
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

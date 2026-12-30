-- Active on-foot ragdoll controller.
-- Keeps the Version 34 BallSocket articulation, but adds weak, deliberately imperfect
-- torso balance, pelvis-driven locomotion, and alternating physical foot impulses.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ActiveRagdollController = {}
local activeStates = {}

local WALK_SPEED = 5.8
local DRIVE_RESPONSE = 12.0
local MAX_DRIVE_FORCE = 18000
local BALANCE_RESPONSIVENESS = 4.2
local BALANCE_MAX_TORQUE = 16000
local STANDING_HEIGHT = 2.75
local FOOT_RESPONSIVENESS = 9
local FOOT_MAX_FORCE = 8500
local GAIT_CYCLES_PER_SECOND = 1.65

local function flatUnit(vector)
    local flat = Vector3.new(vector.X, 0, vector.Z)
    if flat.Magnitude < 0.001 then return Vector3.new(0, 0, -1) end
    return flat.Unit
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

    local attachment = Instance.new("Attachment")
    attachment.Name = "MW_ActiveBalanceAttachment"
    attachment.Parent = pelvis

    local drive = Instance.new("VectorForce")
    drive.Name = "MW_ActivePelvisDrive"
    drive.Attachment0 = attachment
    drive.RelativeTo = Enum.ActuatorRelativeTo.World
    drive.ApplyAtCenterOfMass = true
    drive.Force = Vector3.zero
    drive.Parent = pelvis

    -- Only the pelvis receives horizontal locomotion force. Driving every limb
    -- independently was pulling the articulated rig apart and causing stretch.
    local driveForces = {{body = pelvis, attachment = attachment, force = drive}}

    -- Tighten only the torso/leg chain while on foot. Save the original socket
    -- limits so Stop() can restore the fully passive mounted ragdoll.
    local socketLimits = {}
    local function pairHas(a, b, first, second)
        return a and b and ((a.Name == first and b.Name == second)
            or (a.Name == second and b.Name == first))
    end
    for _, socket in ipairs(character:GetDescendants()) do
        if socket:IsA("BallSocketConstraint") and socket.Attachment0 and socket.Attachment1 then
            local a, b = socket.Attachment0.Parent, socket.Attachment1.Parent
            local upper, lowerTwist, upperTwist
            if pairHas(a, b, "LowerTorso", "UpperTorso") then
                upper, lowerTwist, upperTwist = 28, -22, 22
            elseif (a.Name == "LowerTorso" and b.Name:find("UpperLeg"))
                or (b.Name == "LowerTorso" and a.Name:find("UpperLeg")) then
                upper, lowerTwist, upperTwist = 58, -32, 32
            elseif (a.Name:find("UpperLeg") and b.Name:find("LowerLeg"))
                or (b.Name:find("UpperLeg") and a.Name:find("LowerLeg")) then
                upper, lowerTwist, upperTwist = 105, -12, 12
            elseif (a.Name:find("LowerLeg") and b.Name:find("Foot"))
                or (b.Name:find("LowerLeg") and a.Name:find("Foot")) then
                upper, lowerTwist, upperTwist = 38, -18, 18
            end
            if upper then
                socketLimits[socket] = {
                    upper = socket.UpperAngle,
                    twistLower = socket.TwistLowerAngle,
                    twistUpper = socket.TwistUpperAngle,
                    limitsEnabled = socket.LimitsEnabled,
                    twistEnabled = socket.TwistLimitsEnabled,
                }
                socket.LimitsEnabled = true
                socket.UpperAngle = upper
                socket.TwistLimitsEnabled = true
                socket.TwistLowerAngle = lowerTwist
                socket.TwistUpperAngle = upperTwist
            end
        end
    end

    local alignAttachment = Instance.new("Attachment")
    alignAttachment.Name = "MW_ActiveUprightAttachment"
    alignAttachment.Parent = pelvis

    local align = Instance.new("AlignOrientation")
    align.Name = "MW_ActiveImperfectBalance"
    align.Mode = Enum.OrientationAlignmentMode.OneAttachment
    align.Attachment0 = alignAttachment
    align.RigidityEnabled = false
    align.Responsiveness = BALANCE_RESPONSIVENESS
    align.MaxTorque = BALANCE_MAX_TORQUE
    align.MaxAngularVelocity = 6
    align.CFrame = CFrame.lookAt(Vector3.zero, flatUnit(pelvis.CFrame.LookVector))
    align.Parent = pelvis

    local heightAttachment = Instance.new("Attachment")
    heightAttachment.Name = "MW_ActiveHeightAttachment"
    heightAttachment.Parent = pelvis

    local heightHold = Instance.new("AlignPosition")
    heightHold.Name = "MW_ActiveStandingHeight"
    heightHold.Mode = Enum.PositionAlignmentMode.OneAttachment
    heightHold.Attachment0 = heightAttachment
    heightHold.ApplyAtCenterOfMass = true
    heightHold.RigidityEnabled = false
    heightHold.Responsiveness = 2.8
    heightHold.MaxVelocity = 7
    heightHold.MaxForce = 35000
    heightHold.Position = pelvis.Position + Vector3.new(0, STANDING_HEIGHT, 0)
    heightHold.Parent = pelvis

    local wobble = Instance.new("Torque")
    wobble.Name = "MW_ActiveBalanceWobble"
    wobble.Attachment0 = attachment
    wobble.RelativeTo = Enum.ActuatorRelativeTo.World
    wobble.Torque = Vector3.zero
    wobble.Parent = pelvis

    local righting = Instance.new("Torque")
    righting.Name = "MW_ActiveRightingTorque"
    righting.Attachment0 = attachment
    righting.RelativeTo = Enum.ActuatorRelativeTo.World
    righting.Torque = Vector3.zero
    righting.Parent = pelvis

    local leftFoot = character:FindFirstChild("LeftFoot") or character:FindFirstChild("Left Leg")
    local rightFoot = character:FindFirstChild("RightFoot") or character:FindFirstChild("Right Leg")
    local state = {
        character = character,
        pelvis = pelvis,
        drive = drive,
        driveForces = driveForces,
        attachment = attachment,
        socketLimits = socketLimits,
        align = align,
        alignAttachment = alignAttachment,
        heightHold = heightHold,
        heightAttachment = heightAttachment,
        wobble = wobble,
        righting = righting,
        leftFoot = leftFoot,
        rightFoot = rightFoot,
        direction = Vector3.zero,
        moveTarget = Vector3.new(pelvis.Position.X, 0, pelvis.Position.Z),
        facing = flatUnit(pelvis.CFrame.LookVector),
        stepTimer = 0,
        gaitPhase = 0,
        leftFootAlign = nil,
        rightFootAlign = nil,
        leftFootAttachment = nil,
        rightFootAttachment = nil,
        elapsed = 0,
        stepCount = 0,
    }
    local function makeFootGuide(foot, side)
        if not foot or not foot:IsA("BasePart") then return nil, nil end
        local footAttachment = Instance.new("Attachment")
        footAttachment.Name = "MW_ActiveFootAttachment"
        footAttachment.Parent = foot
        local guide = Instance.new("AlignPosition")
        guide.Name = "MW_ActiveFootStepGuide"
        guide.Mode = Enum.PositionAlignmentMode.OneAttachment
        guide.Attachment0 = footAttachment
        guide.ApplyAtCenterOfMass = true
        guide.RigidityEnabled = false
        guide.Responsiveness = FOOT_RESPONSIVENESS
        guide.MaxVelocity = 9
        guide.MaxForce = 0
        guide.Position = foot.Position
        guide.Parent = foot
        return guide, footAttachment
    end
    state.leftFootAlign, state.leftFootAttachment = makeFootGuide(leftFoot, -1)
    state.rightFootAlign, state.rightFootAttachment = makeFootGuide(rightFoot, 1)

    activeStates[character] = state
    character:SetAttribute("MadWheelRagdollMode", "active")
    character:SetAttribute("MadWheelActiveStepCount", 0)
    humanoid.PlatformStand = true
    humanoid.EvaluateStateMachine = false
    humanoid.AutoRotate = false

    state.connection = RunService.Heartbeat:Connect(function(dt)
        if not character.Parent or humanoid.Health <= 0 or not pelvis.Parent then
            ActiveRagdollController.Stop(character)
            return
        end

        state.elapsed += dt
        local direction = state.direction
        if direction.Magnitude > 0.08 then
            -- Turn with a lag instead of snapping the whole body to the input.
            -- The torso and passive arms retain momentum as the pelvis changes heading.
            local turnAlpha = math.clamp(dt * 2.4, 0, 1)
            state.facing = flatUnit(state.facing:Lerp(direction.Unit, turnAlpha))
        end
        align.CFrame = CFrame.lookAt(Vector3.zero, state.facing)
        local groundParams = RaycastParams.new()
        groundParams.FilterType = Enum.RaycastFilterType.Exclude
        groundParams.FilterDescendantsInstances = {character}
        local ground = Workspace:Raycast(pelvis.Position, Vector3.new(0, -10, 0), groundParams)
        if ground then
            heightHold.Position = Vector3.new(
                pelvis.Position.X, ground.Position.Y + STANDING_HEIGHT, pelvis.Position.Z)
        end

        -- A single pelvis drive moves the body mass without applying artificial
        -- forces to the torso, knees, arms, or hands.
        local velocity = pelvis.AssemblyLinearVelocity
        local horizontalVelocity = Vector3.new(velocity.X, 0, velocity.Z)
        local targetVelocity = direction * WALK_SPEED
        local acceleration = (targetVelocity - horizontalVelocity) * DRIVE_RESPONSE
        local force = Vector3.new(acceleration.X, 0, acceleration.Z) * pelvis.AssemblyMass
        if force.Magnitude > MAX_DRIVE_FORCE then force = force.Unit * MAX_DRIVE_FORCE end
        drive.Force = force
        character:SetAttribute("MadWheelActiveDriveForce", force.Magnitude)

        -- Alternating physical foot guides create a real lift/swing/plant cycle.
        -- The guides act only on feet; hip and knee joints remain articulated.
        if direction.Magnitude > 0.12 and ground then
            state.gaitPhase = (state.gaitPhase + dt * GAIT_CYCLES_PER_SECOND
                * math.clamp(direction.Magnitude, 0.35, 1)) % 1
            local right = state.facing:Cross(Vector3.yAxis).Unit
            local function guideFoot(foot, guide, side, phaseOffset)
                if not foot or not guide then return end
                local phase = (state.gaitPhase + phaseOffset) % 1
                local swing = phase < 0.38
                local progress
                local localZ
                local lift = 0
                if swing then
                    progress = phase / 0.38
                    localZ = -0.58 + 1.16 * progress
                    lift = math.sin(progress * math.pi) * 0.62
                else
                    progress = (phase - 0.38) / 0.62
                    localZ = 0.58 - 1.16 * progress
                end
                local sideOffset = right * (0.43 * side)
                local groundY = ground.Position.Y + foot.Size.Y * 0.5 + lift
                guide.Position = Vector3.new(pelvis.Position.X, groundY, pelvis.Position.Z)
                    + sideOffset + state.facing * localZ
                guide.MaxForce = FOOT_MAX_FORCE
                if state.lastSwing and state.lastSwing[side] == true and not swing then
                    state.stepCount += 1
                    character:SetAttribute("MadWheelActiveStepCount", state.stepCount)
                    foot:ApplyImpulse((direction * 0.7 + Vector3.new(0, 0.18, 0)) * foot.AssemblyMass)
                end
                state.lastSwing = state.lastSwing or {}
                state.lastSwing[side] = swing
            end
            guideFoot(leftFoot, state.leftFootAlign, -1, 0)
            guideFoot(rightFoot, state.rightFootAlign, 1, 0.5)
        else
            if state.leftFootAlign then state.leftFootAlign.MaxForce = 0 end
            if state.rightFootAlign then state.rightFootAlign.MaxForce = 0 end
            state.lastSwing = nil
        end

        -- Continuous low-amplitude disturbance prevents a rigid, robotic stance.
        -- AlignOrientation resists it imperfectly, so the torso sways and can tip.
        wobble.Torque = Vector3.new(
            math.sin(state.elapsed * 2.1) * 420,
            math.sin(state.elapsed * 1.3) * 100,
            math.cos(state.elapsed * 1.8) * 520
        )

        -- A separate physical righting torque activates only after a major tip.
        -- Angular damping avoids an uncontrolled spin; the torque goes quiet
        -- again once the pelvis is closer to upright.
        local up = pelvis.CFrame.UpVector
        local uprightDot = up:Dot(Vector3.yAxis)
        if uprightDot < 0.35 then
            local correctionAxis = up:Cross(Vector3.yAxis)
            righting.Torque = correctionAxis * 22000
                - pelvis.AssemblyAngularVelocity * 2000
        else
            righting.Torque = Vector3.zero
        end

        if direction.Magnitude > 0.2 then
            state.stepTimer += dt
            if state.stepTimer >= STEP_INTERVAL then
                state.stepTimer -= STEP_INTERVAL
                local foot = state.nextLeft and leftFoot or rightFoot
                state.nextLeft = not state.nextLeft
                if foot and foot:IsA("BasePart") and foot.Parent then
                    local params = RaycastParams.new()
                    params.FilterType = Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances = {character}
                    local hit = Workspace:Raycast(foot.Position, Vector3.new(0, -3.2, 0), params)
                    if hit then
                        state.stepCount += 1
                        character:SetAttribute("MadWheelActiveStepCount", state.stepCount)
                        local mass = foot.AssemblyMass
                        foot:ApplyImpulse((direction * 5.0 + Vector3.new(0, 1.2, 0)) * mass)
                    end
                end
            end
        else
            state.stepTimer = 0
        end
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
    local grounded = false
    for _, foot in ipairs({state.leftFoot, state.rightFoot}) do
        if foot and foot:IsA("BasePart") and foot.Parent
            and Workspace:Raycast(foot.Position, Vector3.new(0, -3.2, 0), params) then
            grounded = true
            break
        end
    end
    if not grounded then return false end
    local pelvis = state.pelvis
    pelvis:ApplyImpulse(Vector3.new(0, pelvis.AssemblyMass * 24, 0))
    return true
end

function ActiveRagdollController.Stop(character, nextMode)
    local state = activeStates[character]
    if state then
        activeStates[character] = nil
        if state.connection then state.connection:Disconnect() end
        if state.align then state.align:Destroy() end
        if state.leftFootAlign then state.leftFootAlign:Destroy() end
        if state.rightFootAlign then state.rightFootAlign:Destroy() end
        if state.leftFootAttachment then state.leftFootAttachment:Destroy() end
        if state.rightFootAttachment then state.rightFootAttachment:Destroy() end
        for socket, limits in pairs(state.socketLimits or {}) do
            if socket.Parent then
                socket.LimitsEnabled = limits.limitsEnabled
                socket.UpperAngle = limits.upper
                socket.TwistLimitsEnabled = limits.twistEnabled
                socket.TwistLowerAngle = limits.twistLower
                socket.TwistUpperAngle = limits.twistUpper
            end
        end
        if state.heightHold then state.heightHold:Destroy() end
        if state.heightAttachment then state.heightAttachment:Destroy() end
        for _, driveEntry in ipairs(state.driveForces or {}) do
            if driveEntry.force then driveEntry.force:Destroy() end
            if driveEntry.attachment and driveEntry.attachment ~= state.attachment then
                driveEntry.attachment:Destroy()
            end
        end
        if state.wobble then state.wobble:Destroy() end
        if state.righting then state.righting:Destroy() end
        if state.alignAttachment then state.alignAttachment:Destroy() end
        if state.attachment then state.attachment:Destroy() end
    end
    if character and character.Parent and character:GetAttribute("MadWheelRagdoll") then
        character:SetAttribute("MadWheelRagdollMode", nextMode or "passive")
    end
    return state ~= nil
end

return ActiveRagdollController

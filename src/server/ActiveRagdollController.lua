-- Active on-foot ragdoll controller.
-- Keeps the Version 34 BallSocket articulation, but adds weak, deliberately imperfect
-- torso balance, pelvis-driven locomotion, and alternating physical foot impulses.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ActiveRagdollController = {}
local activeStates = {}

local WALK_SPEED = 7.5
local DRIVE_RESPONSE = 30.0
local MAX_DRIVE_FORCE = 65000
local BALANCE_RESPONSIVENESS = 5.5
local BALANCE_MAX_TORQUE = 22000
local STEP_INTERVAL = 0.42
local STANDING_HEIGHT = 2.65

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

    -- BallSocket-connected body segments are independent physics assemblies.
    -- Apply mass-proportional horizontal drive to each one so contact forces
    -- do not leave the pelvis pushing against a stationary pile of limbs.
    local driveForces = {{body = pelvis, attachment = attachment, force = drive}}
    local seenAssemblies = {[pelvis.AssemblyRootPart or pelvis] = true}
    for _, body in ipairs(character:GetDescendants()) do
        if body:IsA("BasePart") and body ~= pelvis
            and body.Name ~= "HumanoidRootPart"
            and body.Name ~= "MW_RagdollFootCollider"
            -- Arms and hands must remain completely passive: no locomotion force
            -- is applied to them, preserving inertia for weapon sway and turning.
            and body.Name ~= "LeftUpperArm" and body.Name ~= "LeftLowerArm" and body.Name ~= "LeftHand"
            and body.Name ~= "RightUpperArm" and body.Name ~= "RightLowerArm" and body.Name ~= "RightHand"
            and body.Name ~= "Left Arm" and body.Name ~= "Right Arm"
            and not body:FindFirstAncestorOfClass("Accessory")
            and not body.Anchored then
            local assembly = body.AssemblyRootPart or body
            if not seenAssemblies[assembly] then
                seenAssemblies[assembly] = true
                local bodyAttachment = Instance.new("Attachment")
                bodyAttachment.Name = "MW_ActiveDriveAttachment"
                bodyAttachment.Parent = assembly
                local bodyDrive = Instance.new("VectorForce")
                bodyDrive.Name = "MW_ActiveBodyDrive"
                bodyDrive.Attachment0 = bodyAttachment
                bodyDrive.RelativeTo = Enum.ActuatorRelativeTo.World
                bodyDrive.ApplyAtCenterOfMass = true
                bodyDrive.Force = Vector3.zero
                bodyDrive.Parent = assembly
                table.insert(driveForces, {
                    body = assembly,
                    attachment = bodyAttachment,
                    force = bodyDrive,
                })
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
    heightHold.Responsiveness = 4
    heightHold.MaxVelocity = 12
    heightHold.MaxForce = 100000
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
        nextLeft = true,
        elapsed = 0,
        stepCount = 0,
    }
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
        if direction.Magnitude > 0.08 then
            state.moveTarget += direction * WALK_SPEED * dt
        end
        if ground then
            -- Advance a world-space target instead of merely applying weak
            -- forces to a pile of grounded limbs. The spring still acts on
            -- the physical pelvis; legs and arms remain articulated.
            heightHold.Position = Vector3.new(
                state.moveTarget.X, ground.Position.Y + STANDING_HEIGHT, state.moveTarget.Z)
        end

        -- A weak PD-like horizontal drive moves the pelvis. The limbs remain
        -- articulated and collide independently; no upright animation is played.
        local targetVelocity = direction * WALK_SPEED
        for _, driveEntry in ipairs(state.driveForces) do
            local velocity = driveEntry.body.AssemblyLinearVelocity
            local horizontalVelocity = Vector3.new(velocity.X, 0, velocity.Z)
            local acceleration = (targetVelocity - horizontalVelocity) * DRIVE_RESPONSE
            local force = Vector3.new(acceleration.X, 0, acceleration.Z) * driveEntry.body.AssemblyMass

            if force.Magnitude > MAX_DRIVE_FORCE then
                force = force.Unit * MAX_DRIVE_FORCE
            end
            driveEntry.force.Force = force
            if driveEntry.body == pelvis then
                character:SetAttribute("MadWheelActiveDriveForce", force.Magnitude)
            end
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

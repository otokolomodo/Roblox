-- Conservative on-foot controller: one bounded pelvis force only.
-- The articulated limbs remain passive; no foot targets or opposing pose constraints.
local RunService = game:GetService("RunService")

local ActiveRagdollController = {}
local activeStates = {}

local WALK_SPEED = 4.0
local DRIVE_RESPONSE = 8.0
local MAX_DRIVE_FORCE = 9000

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
    attachment.Name = "MW_ActiveDriveAttachment"
    attachment.Parent = pelvis

    local drive = Instance.new("VectorForce")
    drive.Name = "MW_ActivePelvisDrive"
    drive.Attachment0 = attachment
    drive.RelativeTo = Enum.ActuatorRelativeTo.World
    drive.ApplyAtCenterOfMass = true
    drive.Force = Vector3.zero
    drive.Parent = pelvis

    local state = {
        character = character,
        pelvis = pelvis,
        humanoid = humanoid,
        attachment = attachment,
        drive = drive,
        direction = Vector3.zero,
    }
    activeStates[character] = state
    character:SetAttribute("MadWheelRagdollMode", "active")
    humanoid.PlatformStand = true
    humanoid.EvaluateStateMachine = false
    humanoid.AutoRotate = false

    state.connection = RunService.Heartbeat:Connect(function()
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

function ActiveRagdollController.Stop(character, nextMode)
    local state = activeStates[character]
    if state then
        activeStates[character] = nil
        if state.connection then state.connection:Disconnect() end
        if state.drive then state.drive:Destroy() end
        if state.attachment then state.attachment:Destroy() end
    end
    if character and character.Parent and character:GetAttribute("MadWheelRagdoll") then
        character:SetAttribute("MadWheelRagdollMode", nextMode or "passive")
    end
    return state ~= nil
end

return ActiveRagdollController

-- Runs inside Roblox Engine through Open Cloud against an unpublished saved place version.
-- This is a runtime physics test, not a source-text/static assertion.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local function expect(condition, message)
    if not condition then
        error("[PHYSICS TEST FAILED] " .. message, 2)
    end
end

local function relativeAngleDegrees(referencePart, movingPart, before)
    local after = referencePart.CFrame:ToObjectSpace(movingPart.CFrame)
    local delta = before:ToObjectSpace(after)
    local _, angle = delta:ToAxisAngle()
    return math.deg(math.abs(angle))
end

local function measureLimbResponse(referencePart, movingPart, impulsePart, impulse)
    local before = referencePart.CFrame:ToObjectSpace(movingPart.CFrame)
    local impulsePoint = impulsePart.Position + impulsePart.CFrame.RightVector * (impulsePart.Size.X * 0.5)
    impulsePart:ApplyImpulseAtPosition(impulse * impulsePart.AssemblyMass, impulsePoint)
    task.wait(0.65)
    return relativeAngleDegrees(referencePart, movingPart, before)
end

local function measureAngularResponse(referencePart, movingPart, axis, magnitude)
    local before = referencePart.CFrame:ToObjectSpace(movingPart.CFrame)
    movingPart:ApplyAngularImpulse(axis.Unit * movingPart.AssemblyMass * magnitude)
    task.wait(0.65)
    return relativeAngleDegrees(referencePart, movingPart, before)
end

local ragdollBridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke", 10)
expect(ragdollBridge ~= nil, "Unsandboxed production ragdoll bridge missing from test place")

expect(RunService:IsRunning(), "Physics test is not running in an active Roblox server")

-- Exercise the same per-user avatar-description -> generated Character model
-- pipeline used by production, using a stable public test account.
local avatarProbe = ragdollBridge:Invoke("createAvatar", {
    UserId = 1,
    Name = "MadWheelAvatarFactoryProbe",
    DisplayName = "Avatar Factory Probe",
})
expect(avatarProbe and avatarProbe:IsA("Model"), "Avatar factory did not return a Model")
expect(avatarProbe:GetAttribute("MadWheelAvatarUserId") == 1,
    "Generated avatar model did not retain the source UserId")
expect(avatarProbe:GetAttribute("MadWheelRagdollModel") == true,
    "Generated avatar model is not marked as the MadWheel ragdoll character")
expect(avatarProbe:FindFirstChildOfClass("Humanoid") ~= nil,
    "Generated avatar model is missing its Humanoid")
expect(avatarProbe:FindFirstChild("Head") ~= nil
    and avatarProbe:FindFirstChild("HumanoidRootPart") ~= nil,
    "Generated avatar model is missing standard R15 body parts")
local avatarAnimationConstraints = 0
for _, item in ipairs(avatarProbe:GetDescendants()) do
    if item:IsA("AnimationConstraint") then
        avatarAnimationConstraints += 1
    end
end
print(string.format("[PHYSICS TEST] Per-user avatar factory: UserId=1 AJU=%d", avatarAnimationConstraints))
expect(avatarAnimationConstraints > 0,
    "Generated player avatar did not receive Avatar Joint Upgrade constraints")
avatarProbe:Destroy()

local physicsProbe = Instance.new("Part")
physicsProbe.Name = "EnginePhysicsProbe"
physicsProbe.Anchored = false
physicsProbe.CanCollide = false
physicsProbe.Position = Vector3.new(40, 30, 0)
physicsProbe.Parent = Workspace
local probeStartY = physicsProbe.Position.Y
physicsProbe:ApplyImpulse(Vector3.new(0, physicsProbe.AssemblyMass * 100, 0))
task.wait(0.5)
local probeDeltaY = physicsProbe.Position.Y - probeStartY
local probeVelocity = physicsProbe.AssemblyLinearVelocity.Magnitude
print(string.format("[PHYSICS TEST] Free-part engine probe: dy=%.3f velocity=%.3f", probeDeltaY, probeVelocity))
expect(probeDeltaY > 1 or probeVelocity > 10, "Roblox server physics did not advance the free-part probe")
physicsProbe:Destroy()

local floor = Instance.new("Part")
floor.Name = "PhysicsTestFloor"
floor.Anchored = true
floor.Size = Vector3.new(160, 4, 160)
floor.Position = Vector3.new(0, -2, 0)
floor.Material = Enum.Material.Concrete
floor.CanCollide = true
floor.CollisionGroup = "Default"
floor.Parent = Workspace

local collisionProbe = Instance.new("Part")
collisionProbe.Name = "FloorCollisionProbe"
collisionProbe.Anchored = false
collisionProbe.CanCollide = true
collisionProbe.Size = Vector3.new(2, 2, 2)
collisionProbe.CollisionGroup = "Default"
collisionProbe.Position = Vector3.new(40, 20, 0)
collisionProbe.Parent = Workspace
task.wait(1.8)
local collisionProbeBottom = collisionProbe.Position.Y - collisionProbe.Size.Y * 0.5
print(string.format("[PHYSICS TEST] Floor collision probe: bottom=%.2f velocity=%.2f", collisionProbeBottom, collisionProbe.AssemblyLinearVelocity.Magnitude))
expect(collisionProbeBottom > -0.5, "A normal collidable part also fell through the test floor")
collisionProbe:Destroy()

local controlDescription = Instance.new("HumanoidDescription")
local controlRig = Players:CreateHumanoidModelFromDescriptionAsync(controlDescription, Enum.HumanoidRigType.R15)
controlDescription:Destroy()
controlRig.Name = "MadWheelCollisionControlRig"
controlRig.Parent = Workspace
controlRig:PivotTo(CFrame.new(60, 12, 0))
local controlRoot = controlRig:FindFirstChild("HumanoidRootPart")
for _, item in ipairs(controlRig:GetDescendants()) do
    if item:IsA("BasePart") then
        item.Anchored = false
        item.CanCollide = item ~= controlRoot
        item.CollisionGroup = "Default"
        item.Massless = item == controlRoot
    end
end
task.wait(1.8)
local controlMinY = math.huge
for _, item in ipairs(controlRig:GetDescendants()) do
    if item:IsA("BasePart") and item.CanCollide then
        controlMinY = math.min(controlMinY, item.Position.Y - item.Size.Y * 0.5)
    end
end
print(string.format("[PHYSICS TEST] Non-ragdoll R15 collision control lowest point: %.2f", controlMinY))
expect(controlMinY > -0.5, "Non-ragdoll R15 collision control also fell through the floor")
controlRig:Destroy()
-- Use the production arena floor for ragdoll contact; do not leave a second
-- coplanar test floor underneath it, which creates duplicate solver contacts.
floor:Destroy()

-- Verify the actual production arena cylinder independently before testing
-- the articulated rig. This distinguishes arena collision geometry from joint
-- solver/self-collision failures.
local productionArena = Workspace:FindFirstChild("GeneratedArena")
local productionFloor = productionArena and productionArena:FindFirstChild("ArenaCollisionFloor")
expect(productionFloor and productionFloor:IsA("BasePart") and productionFloor.CanCollide,
    "Production ArenaCollisionFloor is missing or non-collidable")
print(string.format("[PHYSICS TEST] Production arena floor: size=%s up=%s topY=%.2f",
    tostring(productionFloor.Size), tostring(productionFloor.CFrame.UpVector),
    productionFloor.Position.Y + productionFloor.Size.Y * 0.5))
local arenaProbe = Instance.new("Part")
arenaProbe.Name = "ProductionArenaCollisionProbe"
arenaProbe.Anchored = false
arenaProbe.CanCollide = true
arenaProbe.Size = Vector3.new(2, 2, 2)
arenaProbe.Position = Vector3.new(40, 20, 0)
arenaProbe.Parent = Workspace
task.wait(1.8)
local arenaProbeBottom = arenaProbe.Position.Y - arenaProbe.Size.Y * 0.5
print(string.format("[PHYSICS TEST] Production arena collision probe: bottom=%.2f velocity=%.2f",
    arenaProbeBottom, arenaProbe.AssemblyLinearVelocity.Magnitude))
expect(arenaProbeBottom > -0.5,
    "A normal collidable part fell through the production ArenaCollisionFloor")
arenaProbe:Destroy()

-- Use the real production ArenaCollisionFloor for the full ragdoll physics test.

local description = Instance.new("HumanoidDescription")
local rig = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
description:Destroy()
expect(rig ~= nil, "Roblox Engine failed to generate an R15 test character")
rig.Name = "MadWheelPhysicsTestRig"
rig.Parent = Workspace
rig:PivotTo(CFrame.new(0, 4.5, 0))

local humanoid = rig:FindFirstChildOfClass("Humanoid")
local root = rig:FindFirstChild("HumanoidRootPart")
local torso = rig:FindFirstChild("UpperTorso")
local leftUpperArm = rig:FindFirstChild("LeftUpperArm")
local leftHand = rig:FindFirstChild("LeftHand")
local lowerTorso = rig:FindFirstChild("LowerTorso")
local rightUpperLeg = rig:FindFirstChild("RightUpperLeg")
local rightLowerLeg = rig:FindFirstChild("RightLowerLeg")
local rightFoot = rig:FindFirstChild("RightFoot")
local head = rig:FindFirstChild("Head")

expect(humanoid and root and torso and leftUpperArm and leftHand and lowerTorso and rightUpperLeg and rightLowerLeg and rightFoot and head,
    "Generated R15 rig is missing required body parts")

local animationCount, motorCount, socketCount = 0, 0, 0
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("AnimationConstraint") then animationCount += 1 end
    if item:IsA("Motor6D") then motorCount += 1 end
    if item:IsA("BallSocketConstraint") then socketCount += 1 end
end
print(string.format("[PHYSICS TEST] Generated rig: AJU=%d Motor6D=%d BallSocket=%d", animationCount, motorCount, socketCount))


local initialCollisionFlags = {}
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") then
        initialCollisionFlags[item] = item.CanCollide
    end
end

local activated = ragdollBridge:Invoke("ragdoll", rig)
expect(activated == true, "EnableRagdoll returned false")
expect(rig:GetAttribute("MadWheelRagdoll") == true, "Ragdoll ready attribute was not set")
local stateAfterActivation = humanoid:GetState()
print("[PHYSICS TEST] Humanoid state after activation: " .. tostring(stateAfterActivation) .. " | RagdollEnabled=" .. tostring(humanoid:GetStateEnabled(Enum.HumanoidStateType.Ragdoll)))
expect(humanoid.PlatformStand == false,
    "AJU ragdoll must not use PlatformStand")
expect(not humanoid:GetStateEnabled(Enum.HumanoidStateType.GettingUp), "GettingUp remained enabled")
expect(humanoid.EvaluateStateMachine == false,
    "Humanoid state machine must be disabled after ragdoll activation")
for part in pairs(initialCollisionFlags) do
    local accessory = part:FindFirstAncestorOfClass("Accessory")
    if part == root or accessory then
        expect(not part.CanCollide, "Root/accessory part must not collide: " .. part.Name)
    else
        expect(part.CanCollide, "Ragdoll body segment must collide with the arena: " .. part.Name)
    end
end

local activeSockets, physicalParts, footColliderCount = 0, 0, 0
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BallSocketConstraint") and item.Enabled then activeSockets += 1 end
    if item:IsA("BasePart") and item.Name == "MW_RagdollFootCollider" then
        footColliderCount += 1
    end
    if item:IsA("BasePart") and item ~= root
        and not item:FindFirstAncestorOfClass("Accessory") and item.CanCollide then
        physicalParts += 1
    end
    if item:IsA("AnimationConstraint") then
        expect(not item.Enabled, "AJU AnimationConstraint remained enabled: " .. item:GetFullName())
        expect(item.IsKinematic == false, "AJU AnimationConstraint remained kinematic: " .. item:GetFullName())
        expect(item.MaxForce == 0 and item.MaxTorque == 0, "AJU AnimationConstraint is not force-free: " .. item:GetFullName())
    end
    if item:IsA("Motor6D") then
        error("[PHYSICS TEST FAILED] Motor6D remained after ragdoll activation: " .. item:GetFullName())
    end
end
print(string.format("[PHYSICS TEST] Body part counts: activeSockets=%d physicalParts=%d footColliders=%d", activeSockets, physicalParts, footColliderCount))
expect(activeSockets >= 6, "Too few active BallSocketConstraints: " .. activeSockets)
for _, socket in ipairs(rig:GetDescendants()) do
    if socket:IsA("BallSocketConstraint") and socket.Enabled then
        expect(socket.MaxFrictionTorque == 0,
            "AJU ragdoll joint must be friction-free: " .. socket.Name)
    end
end

local function hasNoCollisionPair(nameA, nameB)
    for _, item in ipairs(rig:GetDescendants()) do
        if item:IsA("NoCollisionConstraint") and item.Part0 and item.Part1 then
            local a, b = item.Part0.Name, item.Part1.Name
            if (a == nameA and b == nameB) or (a == nameB and b == nameA) then
                return true
            end
        end
    end
    return false
end
for _, pair in ipairs({
    {"LeftFoot", "RightFoot"},
    {"LeftFoot", "RightLowerLeg"},
    {"RightFoot", "LeftLowerLeg"},
    {"LeftLowerLeg", "RightLowerLeg"},
}) do
    expect(hasNoCollisionPair(pair[1], pair[2]),
        "Cross-leg self-collision must be disabled for " .. pair[1] .. " / " .. pair[2])
end
expect(physicalParts >= 6, "Too few collidable body parts: " .. physicalParts)
expect(footColliderCount == 0, "AJU ragdoll must not add custom foot collision parts")

-- Let the rig settle from the same low spawn height used by production.
-- Check floor contact before applying artificial limb impulses.
task.wait(1.8)
local minY = math.huge
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") and item.CanCollide
        and not item:FindFirstAncestorOfClass("Accessory") then
        local halfY = math.abs(item.CFrame.RightVector.Y) * item.Size.X * 0.5
            + math.abs(item.CFrame.UpVector.Y) * item.Size.Y * 0.5
            + math.abs(item.CFrame.LookVector.Y) * item.Size.Z * 0.5
        minY = math.min(minY, item.Position.Y - halfY)
    end
end
print(string.format("[PHYSICS TEST] Lowest body point after natural landing: %.2f", minY))
expect(minY > -0.5, "Ragdoll did not settle on the production arena floor after normal spawn")

local leftShoulderSocket = rig:FindFirstChild("LeftShoulderBallSocket", true)
expect(leftShoulderSocket and leftShoulderSocket.Attachment0,
    "Left shoulder physical socket is missing")
local shoulderAxis = leftShoulderSocket.Attachment0.WorldCFrame.RightVector
local armResponse = measureAngularResponse(torso, leftUpperArm, shoulderAxis, 18)
local rightKneeSocket = rig:FindFirstChild("RightKneeBallSocket", true)
local rightAnkleSocket = rig:FindFirstChild("RightAnkleBallSocket", true)
expect(rightKneeSocket and rightKneeSocket.Attachment0, "Right knee physical socket is missing")
expect(rightAnkleSocket and rightAnkleSocket.Attachment0, "Right ankle physical socket is missing")
local kneeAxis = rightKneeSocket.Attachment0.WorldCFrame.RightVector
local ankleAxis = rightAnkleSocket.Attachment0.WorldCFrame.RightVector
local kneeResponse = measureAngularResponse(rightUpperLeg, rightLowerLeg, kneeAxis, 30)
local ankleResponse = measureAngularResponse(rightLowerLeg, rightFoot, ankleAxis, 30)
local legResponse = math.max(kneeResponse, ankleResponse)
local headResponse = measureLimbResponse(torso, head, head, Vector3.new(0, 10, 0))

print(string.format("[PHYSICS TEST] Relative articulation: arm=%.2f deg knee=%.2f deg ankle=%.2f deg head=%.2f deg | velocities hand=%.2f foot=%.2f head=%.2f",
    armResponse, kneeResponse, ankleResponse, headResponse, leftHand.AssemblyLinearVelocity.Magnitude, rightFoot.AssemblyLinearVelocity.Magnitude, head.AssemblyLinearVelocity.Magnitude))
expect(armResponse > 1, "Arm did not articulate independently under impulse")
expect(legResponse > 2, "Leg did not articulate independently under impulse")
expect(headResponse > 0.5, "Head did not articulate independently under impulse")

local driveBody = lowerTorso
local driveBodies = {}
local seenAssemblies = {}
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") and item ~= root and item.Name ~= "MW_RagdollFootCollider"
        and item.CanCollide and not item:FindFirstAncestorOfClass("Accessory") then
        local assembly = item.AssemblyRootPart or item
        if not seenAssemblies[assembly] then
            seenAssemblies[assembly] = true
            table.insert(driveBodies, assembly)
        end
    end
end
local driveMass = 0
for _, body in ipairs(driveBodies) do
    driveMass += body.AssemblyMass
end
print(string.format("[PHYSICS TEST] Drive assemblies=%d totalMass=%.2f", #driveBodies, driveMass))

local driveForces = {}
for _, body in ipairs(driveBodies) do
    local attachment = Instance.new("Attachment")
    attachment.Name = "MW_PhysicsTestDriveAttachment"
    attachment.Parent = body
    local force = Instance.new("VectorForce")
    force.Name = "MW_PhysicsTestDriveForce"
    force.Attachment0 = attachment
    force.RelativeTo = Enum.ActuatorRelativeTo.World
    force.ApplyAtCenterOfMass = true
    force.Parent = body
    table.insert(driveForces, {body = body, attachment = attachment, force = force})
end

local driveStartX = driveBody.Position.X
local driveStartedAt = os.clock()
while os.clock() - driveStartedAt < 0.8 do
    for _, drive in ipairs(driveForces) do
        local velocity = drive.body.AssemblyLinearVelocity
        local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
        local target = Vector3.new(22, 0, 0)
        local acceleration = (target - horizontal) * 12
        local force = Vector3.new(acceleration.X, 0, acceleration.Z) * drive.body.AssemblyMass
        if force.Magnitude > 45000 then force = force.Unit * 45000 end
        drive.force.Force = force
    end
    RunService.Heartbeat:Wait()
end
local driveDistance = driveBody.Position.X - driveStartX
print(string.format("[PHYSICS TEST] Distributed physical drive displacement: %.2f studs", driveDistance))
for _, drive in ipairs(driveForces) do
    drive.force:Destroy()
    drive.attachment:Destroy()
end
expect(driveDistance > 2, "Ragdoll did not translate under distributed horizontal drive force")

local jumpStartY = driveBody.Position.Y
for _, body in ipairs(driveBodies) do
    body:ApplyImpulse(Vector3.new(0, body.AssemblyMass * 42, 0))
end
task.wait(0.25)
local jumpRise = driveBody.Position.Y - jumpStartY
print(string.format("[PHYSICS TEST] Physical jump rise: %.2f studs", jumpRise))
expect(jumpRise > 0.5, "Ragdoll did not respond to the configured jump impulse")

local collapseApplied = ragdollBridge:Invoke("collapse", rig, 123)
expect(collapseApplied == true, "Production spawn-collapse function refused a valid ragdoll")
task.wait(0.12)
local collapseAngularSpeed = lowerTorso.AssemblyAngularVelocity.Magnitude
print(string.format("[PHYSICS TEST] Spawn collapse angular speed: %.3f", collapseAngularSpeed))
expect(collapseAngularSpeed > 0.1, "Spawn-collapse impulse did not put the ragdoll into visible angular motion")

-- Exercise the production active-on-foot controller on a fresh AJU rig.
-- This isolates active locomotion from the earlier impulse/articulation probes.
local activeDescription = Instance.new("HumanoidDescription")
local activeRig = Players:CreateHumanoidModelFromDescriptionAsync(
    activeDescription, Enum.HumanoidRigType.R15)
activeDescription:Destroy()
expect(activeRig ~= nil, "Roblox Engine failed to generate an active-ragdoll test rig")
activeRig.Name = "MadWheelActivePhysicsTestRig"
activeRig.Parent = Workspace
activeRig:PivotTo(CFrame.new(0, 4.5, 35))
local activeLowerTorso = activeRig:FindFirstChild("LowerTorso")
expect(activeLowerTorso ~= nil, "Active-ragdoll rig is missing LowerTorso")
expect(ragdollBridge:Invoke("ragdoll", activeRig) == true,
    "Production ragdoll conversion failed for the active test rig")
task.wait(1.8)
-- Let the ragdoll land naturally at production spawn height. Do not teleport
-- a live constrained rig into the floor; that injects artificial solver energy.
for _, bodyPart in ipairs(activeRig:GetDescendants()) do
    if bodyPart:IsA("BasePart") and not bodyPart.Anchored then
        bodyPart.AssemblyLinearVelocity = Vector3.zero
        bodyPart.AssemblyAngularVelocity = Vector3.zero
    end
end
task.wait(0.1)

local activeStarted = ragdollBridge:Invoke("activeStart", activeRig)
expect(activeStarted == true, "Production active-ragdoll controller refused a valid ragdoll")
expect(activeRig:GetAttribute("MadWheelRagdollMode") == "active",
    "Active ragdoll mode attribute was not set")
local pelvisTether = activeRig:FindFirstChild("MW_PelvisSoftTether", true)
local pelvisOrientation = activeRig:FindFirstChild("MW_PelvisSoftOrientation", true)
local controllerCapsule = activeRig:FindFirstChild("MW_HalfSwordPelvisController", true)
expect(pelvisTether and pelvisTether:IsA("AlignPosition"),
    "Active controller did not create the compliant pelvis-to-controller tether")
expect(pelvisOrientation and pelvisOrientation:IsA("AlignOrientation"),
    "Active controller did not create the pelvis orientation motor")
expect(controllerCapsule and controllerCapsule:IsA("BasePart") and controllerCapsule.CanCollide,
    "Active controller capsule is missing or cannot contact the arena floor")
expect(controllerCapsule:IsA("Part") and controllerCapsule.Shape == Enum.PartType.Block,
    "Pelvis controller must use an upright block proxy, not a sideways cylinder")
expect(controllerCapsule.Size == Vector3.new(1.2, 2.4, 1.2),
    "Pelvis controller block dimensions are not aligned for vertical support")
expect(controllerCapsule.CFrame.UpVector:Dot(Vector3.yAxis) > 0.8,
    "Pelvis controller cylinder axis is not vertical")
expect(pelvisOrientation.Attachment0.Parent == activeLowerTorso,
    "Pelvis orientation motor is not attached to the physical pelvis")
expect(controllerCapsule:FindFirstChild("MW_PelvisControllerDrive") == nil,
    "Hidden pelvis VectorForce still drives horizontal sliding")
local headDamping = activeRig:FindFirstChild("MW_ActiveHeadDamping", true)
expect(headDamping == nil,
    "Head must remain a passive floppy AJU joint, not be stabilized by an orientation actuator")
task.wait(1.2)
local uprightDot = activeLowerTorso.CFrame.UpVector:Dot(Vector3.yAxis)
print(string.format("[PHYSICS TEST] Upright torso alignment: dot=%.3f", uprightDot))
expect(uprightDot > 0.8,
    "Active ragdoll failed to hold its torso in a near-upright standing orientation")
for _, actuatorName in ipairs({
    "MW_LeftUpperPose", "MW_LeftLowerPose", "MW_RightUpperPose", "MW_RightLowerPose"
}) do
    expect(activeRig:FindFirstChild(actuatorName, true) ~= nil,
        "Physical active hip/knee pose actuator is missing: " .. actuatorName)
end
local activeStartPosition = activeLowerTorso.Position
local activeMoveAccepted = ragdollBridge:Invoke("activeMove", activeRig, Vector3.new(1, 0, 0))
expect(activeMoveAccepted == true, "Active controller rejected a valid movement direction")
task.wait(1.35)
local activeMoveDistance = (Vector3.new(activeLowerTorso.Position.X, 0, activeLowerTorso.Position.Z)
    - Vector3.new(activeStartPosition.X, 0, activeStartPosition.Z)).Magnitude
local activeStepImpulseCount = activeRig:GetAttribute("MadWheelStepImpulseCount") or 0
local activeGroundedFeet = activeRig:GetAttribute("MadWheelFootGroundedCount") or 0
local activeStepCount = activeRig:GetAttribute("MadWheelFootStepCount") or 0
local leftGroundName = activeRig:GetAttribute("MadWheelLeftFootGroundName") or "none"
local rightGroundName = activeRig:GetAttribute("MadWheelRightFootGroundName") or "none"
local leftGroundY = activeRig:GetAttribute("MadWheelLeftFootGroundY") or -999
local rightGroundY = activeRig:GetAttribute("MadWheelRightFootGroundY") or -999
local activePelvisSpeed = Vector3.new(activeLowerTorso.AssemblyLinearVelocity.X, 0,
    activeLowerTorso.AssemblyLinearVelocity.Z).Magnitude
print(string.format("[PHYSICS TEST] Foot-plant locomotion: distance=%.2f stepImpulses=%d groundedFeet=%d steps=%d speed=%.2f surfaces=%s/%.2f,%s/%.2f",
    activeMoveDistance, activeStepImpulseCount, activeGroundedFeet, activeStepCount,
    activePelvisSpeed, leftGroundName, leftGroundY, rightGroundName, rightGroundY))

-- Sample across several frames so the alternating gait is caught in its
-- actual split-foot phase, not at an accidental moment when both feet align.
local forwardAxis = Vector3.new(1, 0, 0)
local gaitLeftFoot = activeRig:FindFirstChild("LeftFoot")
local gaitRightFoot = activeRig:FindFirstChild("RightFoot")
expect(gaitLeftFoot and gaitRightFoot, "Physical feet missing during pelvis placement test")
local controllerAttachment = controllerCapsule:FindFirstChild("MW_ControllerAttachment")
expect(controllerAttachment ~= nil, "Pelvis controller attachment missing")
local maxFootSpan = 0
local bestPelvisFraction = 0
local bestTargetError = math.huge
local bestLateralSpan = 0
local bestRearProjection, bestFrontProjection, bestPelvisProjection, bestTargetProjection = 0, 0, 0, 0
for _ = 1, 30 do
    task.wait(0.05)
    local leftProjection = gaitLeftFoot.Position:Dot(forwardAxis)
    local rightProjection = gaitRightFoot.Position:Dot(forwardAxis)
    local rearProjection = math.min(leftProjection, rightProjection)
    local frontProjection = math.max(leftProjection, rightProjection)
    local footSpan = frontProjection - rearProjection
    if footSpan > maxFootSpan then
        maxFootSpan = footSpan
        local pelvisProjection = activeLowerTorso.Position:Dot(forwardAxis)
        local targetProjection = controllerAttachment.WorldPosition:Dot(forwardAxis)
        bestPelvisFraction = (pelvisProjection - rearProjection) / footSpan
        bestTargetError = math.abs(pelvisProjection - targetProjection)
        bestRearProjection, bestFrontProjection = rearProjection, frontProjection
        bestPelvisProjection, bestTargetProjection = pelvisProjection, targetProjection
    end
    bestLateralSpan = math.max(bestLateralSpan,
        math.abs(gaitLeftFoot.Position.Z - gaitRightFoot.Position.Z))
end
print(string.format("[PHYSICS TEST] Lateral stance width: %.2f studs", bestLateralSpan))
print(string.format("[PHYSICS TEST] Pelvis foot-span position: fraction=%.3f target=0.400 span=%.2f pelvisX=%.2f rearX=%.2f frontX=%.2f",
    bestPelvisFraction, maxFootSpan, bestPelvisProjection, bestRearProjection, bestFrontProjection))
print(string.format("[PHYSICS TEST] Pelvis target tracking: physicalX=%.2f targetX=%.2f error=%.2f",
    bestPelvisProjection, bestTargetProjection, bestTargetError))
expect(maxFootSpan > 0.6, "Walking gait did not create a measurable front/rear foot span")
expect(bestLateralSpan > 1.2,
    "Foot stance width did not preserve the doubled lateral spacing")
expect(bestTargetError < 2.5,
    "Physical pelvis is lagging too far behind its foot-span target")
expect(bestPelvisFraction >= 0.25 and bestPelvisFraction <= 0.55,
    "Physical pelvis is outside the intended rear-biased interval between the feet")
expect(activeStepImpulseCount > 0, "No propulsion impulse was generated by a completed foot plant")
expect(activeMoveDistance > 2.5,
    "Walking speed/displacement is below the requested faster gait threshold")
local measuredForwardLean = activeRig:GetAttribute("MadWheelTorsoForwardLeanDegrees") or 999
local measuredFootLift = activeRig:GetAttribute("MadWheelMaxObservedFootLift") or 0
local measuredHeadSpeed = activeRig:GetAttribute("MadWheelHeadAngularSpeed") or 999
local measuredTorsoSway = activeRig:GetAttribute("MadWheelTorsoSwayPeakDegrees") or 0
print(string.format("[PHYSICS TEST] Posture and gait: forwardLean=%.1fdeg maxFootLift=%.2f torsoSwayPeak=%.1fdeg headAngularSpeed=%.2f",
    measuredForwardLean, measuredFootLift, measuredTorsoSway, measuredHeadSpeed))
expect(measuredTorsoSway > 3,
    "Torso did not show measurable dynamic sway during active gait")
expect(measuredTorsoSway <= 45,
    "Torso exceeded the 45-degree physical sway safety envelope")
expect(math.abs(measuredForwardLean) < 45,
    "Upper torso is folding too far forward during sustained movement")
expect(measuredFootLift > 0.35,
    "Swinging foot never achieved visible clearance above the floor")
expect(activeRig:FindFirstChild("MW_SoftHeadDamping", true) == nil,
    "Head must remain fully passive instead of being orientation-stabilized")
expect(activeRig:FindFirstChild("MW_SoftTorsoSway", true) ~= nil,
    "Compliant torso sway actuator was not created")
local activeHumanoid = activeRig:FindFirstChildOfClass("Humanoid")
expect(activeHumanoid and activeHumanoid.Health > 0,
    "Active ragdoll Humanoid died during movement; neck/rig state was lost")
expect(activeHumanoid.RequiresNeck == false,
    "AJU ragdoll must not require a Motor6D neck after the neck is converted to a BallSocket")

expect(ragdollBridge:Invoke("activeMove", activeRig, Vector3.zero) == true,
    "Active controller rejected neutral movement input")
task.wait(0.12)
local stepCountAtNeutral = activeRig:GetAttribute("MadWheelFootStepCount") or 0
task.wait(0.5)
local stepCountAfterNeutral = activeRig:GetAttribute("MadWheelFootStepCount") or 0
expect(stepCountAfterNeutral - stepCountAtNeutral <= 1,
    "Foot gait kept starting repeated steps after movement input returned to zero")
local reverseFacing = activeRig:FindFirstChild("MW_HalfSwordPelvisController")
expect(reverseFacing ~= nil, "Pelvis heading controller is missing")
local backwardDirection = -Vector3.new(reverseFacing.CFrame.LookVector.X, 0,
    reverseFacing.CFrame.LookVector.Z).Unit
local backwardStart = activeLowerTorso.Position
expect(ragdollBridge:Invoke("activeMove", activeRig, backwardDirection) == true,
    "Active controller rejected backward movement input")
task.wait(1.1)
local backwardDelta = Vector3.new(
    activeLowerTorso.Position.X - backwardStart.X, 0,
    activeLowerTorso.Position.Z - backwardStart.Z)
local backwardTravel = backwardDelta:Dot(backwardDirection)
print(string.format("[PHYSICS TEST] Backward gait travel: %.2f studs", backwardTravel))
expect(backwardTravel > 0.25,
    "Pulling the movement input backward did not move the character backward")

-- Verify lateral and diagonal joystick vectors also produce physical travel.
local facingNow = Vector3.new(reverseFacing.CFrame.LookVector.X, 0,
    reverseFacing.CFrame.LookVector.Z).Unit
local rightDirection = facingNow:Cross(Vector3.yAxis).Unit
for _, sample in ipairs({
    {name = "right", direction = rightDirection},
    {name = "left", direction = -rightDirection},
    {name = "forward-right", direction = (facingNow + rightDirection).Unit},
    {name = "backward-left", direction = (-facingNow - rightDirection).Unit},
}) do
    expect(ragdollBridge:Invoke("activeMove", activeRig, Vector3.zero) == true,
        "Active controller rejected neutral input before " .. sample.name .. " probe")
    task.wait(0.45)
    local start = activeLowerTorso.Position
    expect(ragdollBridge:Invoke("activeMove", activeRig, sample.direction) == true,
        "Active controller rejected " .. sample.name .. " input")
    task.wait(0.9)
    local delta = Vector3.new(activeLowerTorso.Position.X - start.X, 0,
        activeLowerTorso.Position.Z - start.Z)
    local travel = delta:Dot(sample.direction)
    local activeUpperTorso = activeRig:FindFirstChild("UpperTorso")
    expect(activeUpperTorso ~= nil, "Active torso missing during directional lean probe")
    local opposingLean = activeUpperTorso.CFrame.UpVector:Dot(sample.direction)
    local controllerCapsule = activeRig:FindFirstChild("MW_HalfSwordPelvisController")
    expect(controllerCapsule ~= nil, "Active pelvis controller missing during " .. sample.name)
    local facingDot = controllerCapsule.CFrame.LookVector:Dot(sample.direction)
    local torsoSpring = activeRig:FindFirstChild("MW_SoftTorsoSway", true)
    expect(torsoSpring ~= nil, "Torso spring missing during " .. sample.name)
    local targetOpposingLean = torsoSpring.CFrame.UpVector:Dot(sample.direction)
    print(string.format("[PHYSICS TEST] %s gait travel: %.2f studs opposingLean=%.3f targetLean=%.3f facingDot=%.3f",
        sample.name, travel, opposingLean, targetOpposingLean, facingDot))
    expect(targetOpposingLean < -0.12,
        "Torso spring target did not lean opposite " .. sample.name .. " movement")
    expect(travel > 0.4,
        "Physical gait did not travel sufficiently in " .. sample.name .. " direction")
    expect(facingDot > 0.65,
        "Character heading did not turn into " .. sample.name .. " movement")
    expect(opposingLean < -0.015,
        "Torso did not physically lean opposite " .. sample.name .. " movement")
end
expect(ragdollBridge:Invoke("activeMove", activeRig, Vector3.zero) == true,
    "Active controller rejected neutral input after backward movement")
local footGroundDeadline = os.clock() + 1.5
while (activeRig:GetAttribute("MadWheelFootGroundedCount") or 0) == 0
    and os.clock() < footGroundDeadline do
    task.wait(0.1)
end
expect((activeRig:GetAttribute("MadWheelFootGroundedCount") or 0) > 0,
    "A foot did not return to the floor after backward walking")
local activeGroundParams = RaycastParams.new()
activeGroundParams.FilterType = Enum.RaycastFilterType.Exclude
activeGroundParams.FilterDescendantsInstances = {activeRig}
local activeGroundedPart = nil
for _, part in ipairs(activeRig:GetDescendants()) do
    if part:IsA("BasePart") and part.CanCollide
        and not part:FindFirstAncestorOfClass("Accessory") then
        if Workspace:Raycast(part.Position, Vector3.new(0, -2.5, 0), activeGroundParams) then
            activeGroundedPart = part.Name
            break
        end
    end
end
expect(activeGroundedPart ~= nil, "Active ragdoll test rig was not grounded before jump probe")

local jumpStartY = activeLowerTorso.Position.Y
local activeJumpAccepted = ragdollBridge:Invoke("activeJump", activeRig)
print("[PHYSICS TEST] Active jump accepted while grounded: " .. tostring(activeJumpAccepted))
expect(activeJumpAccepted == true,
    "Production active controller rejected jump despite grounded body contact")
task.wait(0.25)
local activeJumpRise = activeLowerTorso.Position.Y - jumpStartY
print(string.format("[PHYSICS TEST] Active jump rise: %.2f studs", activeJumpRise))
expect(activeJumpRise > 0.5,
    "Production active jump accepted input but did not lift the physical ragdoll")

local activeStartPosition = activeLowerTorso.Position
local activeMoveAccepted = ragdollBridge:Invoke("activeMove", activeRig, Vector3.new(1, 0, 0))
expect(activeMoveAccepted == true, "Active controller rejected a valid movement direction")
task.wait(1.35)
local activeMoveDistance = (Vector3.new(activeLowerTorso.Position.X, 0, activeLowerTorso.Position.Z)
    - Vector3.new(activeStartPosition.X, 0, activeStartPosition.Z)).Magnitude
local activeStepImpulseCount = activeRig:GetAttribute("MadWheelStepImpulseCount") or 0
local activePelvisSpeed = Vector3.new(activeLowerTorso.AssemblyLinearVelocity.X, 0,
    activeLowerTorso.AssemblyLinearVelocity.Z).Magnitude
local leftFoot = activeRig:FindFirstChild("LeftFoot")
local rightFoot = activeRig:FindFirstChild("RightFoot")
expect(leftFoot and rightFoot, "Active rig is missing physical feet")
local leftFootStart, rightFootStart = leftFoot.Position, rightFoot.Position
local leftStep = activeRig:FindFirstChild("MW_LeftFootStepServo", true)
local rightStep = activeRig:FindFirstChild("MW_RightFootStepServo", true)
expect(leftStep and rightStep, "Procedural foot-step servos were not created")
local leftStepObserved, rightStepObserved = false, false
for _ = 1, 24 do
    task.wait(0.05)
    leftStepObserved = leftStepObserved or leftStep.Enabled
    rightStepObserved = rightStepObserved or rightStep.Enabled
end
local footGroundParams = RaycastParams.new()
footGroundParams.FilterType = Enum.RaycastFilterType.Exclude
footGroundParams.FilterDescendantsInstances = {activeRig}
local leftGroundHit = Workspace:Raycast(leftFoot.Position, Vector3.new(0, -4, 0), footGroundParams)
local rightGroundHit = Workspace:Raycast(rightFoot.Position, Vector3.new(0, -4, 0), footGroundParams)
print(string.format("[PHYSICS TEST] Foot contact diagnostics: leftY=%.2f rightY=%.2f leftSizeY=%.2f rightSizeY=%.2f leftBottom=%.2f rightBottom=%.2f leftGround=%s rightGround=%s leftTargetY=%.2f rightTargetY=%.2f leftCollide=%s rightCollide=%s",
    leftFoot.Position.Y, rightFoot.Position.Y, leftFoot.Size.Y, rightFoot.Size.Y,
    leftFoot.Position.Y - leftFoot.Size.Y * 0.5, rightFoot.Position.Y - rightFoot.Size.Y * 0.5,
    tostring(leftGroundHit ~= nil), tostring(rightGroundHit ~= nil),
    leftStep.Position.Y, rightStep.Position.Y, tostring(leftFoot.CanCollide), tostring(rightFoot.CanCollide)))
local footTravel = math.max((leftFoot.Position - leftFootStart).Magnitude,
    (rightFoot.Position - rightFootStart).Magnitude)
print(string.format("[PHYSICS TEST] Active on-foot gait: distance=%.2f stepImpulses=%d speed=%.2f footTravel=%.2f leftServo=%s rightServo=%s",
    activeMoveDistance, activeStepImpulseCount, activePelvisSpeed, footTravel,
    tostring(leftStepObserved), tostring(rightStepObserved)))
expect(activeStepImpulseCount > 0, "Active controller produced no foot-plant propulsion impulse")
expect(activeMoveDistance > 1.5,
    "Leg-driven locomotion is too weak: forward body displacement must exceed 1.5 studs in 1.35 seconds")
local activeHumanoid = activeRig:FindFirstChildOfClass("Humanoid")
expect(activeHumanoid and activeHumanoid.Health > 0,
    "Active ragdoll Humanoid died during movement; neck/rig state was lost")
expect(activeHumanoid.RequiresNeck == false,
    "AJU ragdoll must not require a Motor6D neck after the neck is converted to a BallSocket")
expect(leftStepObserved or rightStepObserved or footTravel > 0.12,
    "Procedural ground-traced gait did not move either physical foot")

-- Neutral input must stop new foot-plant propulsion impulses.
expect(ragdollBridge:Invoke("activeMove", activeRig, Vector3.zero) == true,
    "Active controller rejected neutral movement input")
task.wait(0.12)
local impulseCountAtNeutral = activeRig:GetAttribute("MadWheelStepImpulseCount") or 0
task.wait(0.5)
local impulseCountAfterNeutral = activeRig:GetAttribute("MadWheelStepImpulseCount") or 0
expect(impulseCountAfterNeutral - impulseCountAtNeutral <= 1,
    "Foot-plant propulsion kept firing after movement input returned to zero")
expect(activeRig:FindFirstChild("MW_PelvisControllerDrive", true) == nil,
    "Continuous pelvis drive was reintroduced")
local activeGroundParams = RaycastParams.new()
activeGroundParams.FilterType = Enum.RaycastFilterType.Exclude
activeGroundParams.FilterDescendantsInstances = {activeRig}
local activeGroundedPart = nil
for _, part in ipairs(activeRig:GetDescendants()) do
    if part:IsA("BasePart") and part.CanCollide
        and not part:FindFirstAncestorOfClass("Accessory") then
        if Workspace:Raycast(part.Position, Vector3.new(0, -2.5, 0), activeGroundParams) then
            activeGroundedPart = part.Name
            break
        end
    end
end
expect(activeGroundedPart ~= nil, "Active ragdoll test rig was not grounded before jump probe")

local jumpStartY = activeLowerTorso.Position.Y
local activeJumpAccepted = ragdollBridge:Invoke("activeJump", activeRig)
print("[PHYSICS TEST] Active jump accepted while grounded: " .. tostring(activeJumpAccepted))
expect(activeJumpAccepted == true,
    "Production active controller rejected jump despite grounded body contact")
task.wait(0.25)
local activeJumpRise = activeLowerTorso.Position.Y - jumpStartY
print(string.format("[PHYSICS TEST] Active jump rise: %.2f studs", activeJumpRise))
expect(activeJumpRise > 0.5,
    "Production active jump accepted input but did not lift the physical ragdoll")

local activeLeftUpperArm = activeRig:FindFirstChild("LeftUpperArm")
local activeLeftHand = activeRig:FindFirstChild("LeftHand")
local activeTorso = activeRig:FindFirstChild("UpperTorso")
expect(activeLeftUpperArm and activeLeftHand and activeTorso,
    "Active rig is missing passive-arm test parts")
local passiveArmResponse = measureLimbResponse(
    activeTorso, activeLeftUpperArm, activeLeftHand, Vector3.new(0, 0.8, -36))
print(string.format("[PHYSICS TEST] Active-mode passive arm response: %.2f degrees", passiveArmResponse))
expect(passiveArmResponse > 5,
    "Arm failed to swing independently while active locomotion was running")

-- Active balance recovery is not yet enabled; verify the physical gait and passive-arm contract first.

local activeStopped = ragdollBridge:Invoke("activeStop", activeRig, "passive")
expect(activeStopped == true, "Active controller did not stop cleanly")
expect(activeRig:GetAttribute("MadWheelRagdollMode") == "passive",
    "Stopping active control did not restore passive mode")
expect(activeRig:GetAttribute("MadWheelRagdoll") == true,
    "Stopping active control unexpectedly removed the physical ragdoll")
for _, jointName in ipairs({"LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle", "Waist"}) do
    local socket = activeRig:FindFirstChild(jointName .. "BallSocket", true)
    expect(socket and socket.Enabled,
        "Stopping active control did not restore passive joint socket: " .. jointName)
end
expect(activeRig:FindFirstChild("MW_HalfSwordPelvisController", true) == nil,
    "Active controller capsule survived Stop()")
expect(activeRig:FindFirstChild("MW_PelvisSoftTether", true) == nil,
    "Active pelvis tether survived Stop()")
for _, item in ipairs(activeRig:GetDescendants()) do
    if item.Name == "MW_PelvisControllerDrive" or item.Name == "MW_ControllerHeading"
        or item.Name == "MW_PelvisSoftOrientation" then
        error("[PHYSICS TEST FAILED] Active actuator survived Stop(): " .. item.Name)
    end
end
print(string.format("[PHYSICS TEST] Active ragdoll lifecycle passed: distance=%.2f jump=%s",
    activeMoveDistance, tostring(activeJumpAccepted)))
activeRig:Destroy()

print(string.format("[PHYSICS TEST PASS] AJU=%d Motor6D=%d activeSockets=%d collidableParts=%d arm=%.2f leg=%.2f head=%.2f",
    animationCount, motorCount, activeSockets, physicalParts, armResponse, legResponse, headResponse))

rig:Destroy()
return {
    passed = true,
    animationConstraints = animationCount,
    motor6D = motorCount,
    activeSockets = activeSockets,
    collidableParts = physicalParts,
    armResponseDegrees = armResponse,
    legResponseDegrees = legResponse,
    headResponseDegrees = headResponse,
    lowestBodyPoint = minY,
    driveDistance = driveDistance,
    jumpRise = jumpRise,
}
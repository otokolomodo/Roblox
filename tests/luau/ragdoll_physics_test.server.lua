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

local description = Instance.new("HumanoidDescription")
local rig = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
description:Destroy()
expect(rig ~= nil, "Roblox Engine failed to generate an R15 test character")
rig.Name = "MadWheelPhysicsTestRig"
rig.Parent = Workspace
rig:PivotTo(CFrame.new(0, 40, 0))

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

local activated = ragdollBridge:Invoke("ragdoll", rig)
expect(activated == true, "EnableRagdoll returned false")
expect(rig:GetAttribute("MadWheelRagdoll") == true, "Ragdoll ready attribute was not set")
local stateAfterActivation = humanoid:GetState()
print("[PHYSICS TEST] Humanoid state after activation: " .. tostring(stateAfterActivation) .. " | RagdollEnabled=" .. tostring(humanoid:GetStateEnabled(Enum.HumanoidStateType.Ragdoll)))
expect(not humanoid:GetStateEnabled(Enum.HumanoidStateType.GettingUp), "GettingUp remained enabled")

local activeSockets, physicalParts, footColliderCount = 0, 0, 0
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BallSocketConstraint") and item.Enabled then activeSockets += 1 end
    if item:IsA("BasePart") and item.Name == "MW_RagdollFootCollider" then footColliderCount += 1 end
    if item:IsA("BasePart") and item ~= root and item.Name ~= "MW_RagdollFootCollider"
        and not item:FindFirstAncestorOfClass("Accessory") and item.CanCollide then
        physicalParts += 1
    end
    if item:IsA("AnimationConstraint") then
        expect(item.Enabled, "AJU AnimationConstraint was disabled: " .. item:GetFullName())
        expect(item.IsKinematic == false, "AJU AnimationConstraint remained kinematic: " .. item:GetFullName())
        expect(item.MaxForce == 0 and item.MaxTorque == 0, "AJU AnimationConstraint is not force-free: " .. item:GetFullName())
    end
    if item:IsA("Motor6D") then
        error("[PHYSICS TEST FAILED] Motor6D remained after ragdoll activation: " .. item:GetFullName())
    end
end
print(string.format("[PHYSICS TEST] Body part counts: activeSockets=%d physicalParts=%d footColliders=%d", activeSockets, physicalParts, footColliderCount))
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") then
        print(string.format("[PHYSICS TEST] PART %s CanCollide=%s root=%s accessory=%s massless=%s",
            item.Name, tostring(item.CanCollide), tostring(item == root),
            tostring(item:FindFirstAncestorOfClass("Accessory") ~= nil), tostring(item.Massless)))
    end
end
expect(activeSockets >= 6, "Too few active BallSocketConstraints: " .. activeSockets)
expect(physicalParts >= 6, "Too few collidable body parts: " .. physicalParts)
expect(footColliderCount == 2, "Expected two anti-tunneling foot colliders, found " .. footColliderCount)

task.wait(0.1)
local armResponse = measureLimbResponse(torso, leftUpperArm, leftHand, Vector3.new(0, 0.8, -70))
local kneeResponse = measureLimbResponse(rightUpperLeg, rightLowerLeg, rightFoot, Vector3.new(125, 1.2, 0))
local ankleResponse = measureLimbResponse(rightLowerLeg, rightFoot, rightFoot, Vector3.new(-115, 1.2, 0))
local legResponse = math.max(kneeResponse, ankleResponse)
local headResponse = measureLimbResponse(torso, head, head, Vector3.new(0, 75, 0))

print(string.format("[PHYSICS TEST] Relative articulation: arm=%.2f deg knee=%.2f deg ankle=%.2f deg head=%.2f deg | velocities hand=%.2f foot=%.2f head=%.2f",
    armResponse, kneeResponse, ankleResponse, headResponse, leftHand.AssemblyLinearVelocity.Magnitude, rightFoot.AssemblyLinearVelocity.Magnitude, head.AssemblyLinearVelocity.Magnitude))
expect(armResponse > 5, "Arm did not articulate independently under impulse")
expect(legResponse > 2, "Leg did not articulate independently under impulse")
expect(headResponse > 5, "Head did not articulate independently under impulse")

task.wait(1.5)

local minY = math.huge
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") and item.CanCollide and not item:FindFirstAncestorOfClass("Accessory") then
        minY = math.min(minY, item.Position.Y - item.Size.Y * 0.5)
    end
end
print(string.format("[PHYSICS TEST] Lowest collidable body point: %.2f", minY))
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("NoCollisionConstraint") then
        print(string.format("[PHYSICS TEST] NO-COLLISION %s: %s <-> %s",
            item.Name, item.Part0 and item.Part0:GetFullName() or "nil", item.Part1 and item.Part1:GetFullName() or "nil"))
    elseif item:IsA("BasePart") and item.CanCollide and not item:FindFirstAncestorOfClass("Accessory") then
        local halfY = math.abs(item.CFrame.RightVector.Y) * item.Size.X * 0.5
            + math.abs(item.CFrame.UpVector.Y) * item.Size.Y * 0.5
            + math.abs(item.CFrame.LookVector.Y) * item.Size.Z * 0.5
        local aabbBottom = item.Position.Y - halfY
        if item.Name == "LeftFoot" or item.Name == "RightFoot" or item.Name == "LeftLowerLeg" or item.Name == "RightLowerLeg" then
            print(string.format("[PHYSICS TEST] LEG PART %s posY=%.2f size=%s rot=%s bottom=%.2f aabbBottom=%.2f collide=%s group=%s massless=%s",
                item.Name, item.Position.Y, tostring(item.Size), tostring(item.Orientation),
                item.Position.Y - item.Size.Y * 0.5, aabbBottom,
                tostring(item.CanCollide), item.CollisionGroup, tostring(item.Massless)))
        end
    end
end
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") and item.CanCollide and not item:FindFirstAncestorOfClass("Accessory") then
        local bottom = item.Position.Y - item.Size.Y * 0.5
        if bottom < -0.5 then
            local touching = {}
            for _, other in ipairs(item:GetTouchingParts()) do
                table.insert(touching, other:GetFullName())
            end
            print(string.format("[PHYSICS TEST] BELOW FLOOR: %s posY=%.2f bottom=%.2f group=%s velocity=%.2f touching=%s",
                item.Name, item.Position.Y, bottom, item.CollisionGroup, item.AssemblyLinearVelocity.Magnitude,
                table.concat(touching, ";")))
        end
    end
end
expect(minY > -2.5, "Ragdoll body fell through the test floor")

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
expect(collapseAngularSpeed > 0.5, "Spawn-collapse impulse did not put the ragdoll into visible angular motion")

-- Exercise the production active-on-foot controller on a fresh AJU rig.
-- This isolates active locomotion from the earlier impulse/articulation probes.
local activeDescription = Instance.new("HumanoidDescription")
local activeRig = Players:CreateHumanoidModelFromDescriptionAsync(
    activeDescription, Enum.HumanoidRigType.R15)
activeDescription:Destroy()
expect(activeRig ~= nil, "Roblox Engine failed to generate an active-ragdoll test rig")
activeRig.Name = "MadWheelActivePhysicsTestRig"
activeRig.Parent = Workspace
activeRig:PivotTo(CFrame.new(0, 8, 35))
local activeLowerTorso = activeRig:FindFirstChild("LowerTorso")
expect(activeLowerTorso ~= nil, "Active-ragdoll rig is missing LowerTorso")
expect(ragdollBridge:Invoke("ragdoll", activeRig) == true,
    "Production ragdoll conversion failed for the active test rig")
task.wait(1.8)
-- Reset the whole rig to a neutral near-ground pose, then clear residual
-- tumble velocity so the gait probe begins with both feet near the floor.
activeRig:PivotTo(CFrame.new(0, 5, 35))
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
local activeDrive, activeBalance, activeWobble, activeRighting = nil, nil, nil, nil
local activeDriveCount = 0
for _, item in ipairs(activeRig:GetDescendants()) do
    if item:IsA("VectorForce") and item.Name == "MW_ActivePelvisDrive" then activeDrive = item end
    if item:IsA("VectorForce") and item.Name == "MW_ActiveBodyDrive" then activeDriveCount += 1 end
    if item:IsA("AlignOrientation") and item.Name == "MW_ActiveImperfectBalance" then activeBalance = item end
    if item:IsA("Torque") and item.Name == "MW_ActiveBalanceWobble" then activeWobble = item end
    if item:IsA("Torque") and item.Name == "MW_ActiveRightingTorque" then activeRighting = item end
end
expect(activeDrive ~= nil, "Active pelvis VectorForce was not created")
expect(activeDriveCount == 0, "Active controller still applies locomotion force to non-pelvis body assemblies")
expect(activeBalance ~= nil, "Weak active balance AlignOrientation was not created")
local footGuideCount = 0
for _, item in ipairs(activeRig:GetDescendants()) do
    if item:IsA("AlignPosition") and item.Name == "MW_ActiveFootStepGuide" then footGuideCount += 1 end
end
expect(footGuideCount == 2, "Active gait did not create two physical foot step guides")
expect(activeWobble ~= nil, "Active balance disturbance Torque was not created")
expect(activeRighting ~= nil, "Active physical righting Torque was not created")

local activeStartPosition = activeLowerTorso.Position
local activeMoveAccepted = ragdollBridge:Invoke("activeMove", activeRig, Vector3.new(1, 0, 0))
expect(activeMoveAccepted == true, "Active controller rejected a valid movement direction")
task.wait(1.35)
local activeMoveDistance = (Vector3.new(activeLowerTorso.Position.X, 0, activeLowerTorso.Position.Z)
    - Vector3.new(activeStartPosition.X, 0, activeStartPosition.Z)).Magnitude
local activeStepCount = activeRig:GetAttribute("MadWheelActiveStepCount") or 0
local activeDriveForce = activeRig:GetAttribute("MadWheelActiveDriveForce") or 0
local activePelvisSpeed = Vector3.new(activeLowerTorso.AssemblyLinearVelocity.X, 0,
    activeLowerTorso.AssemblyLinearVelocity.Z).Magnitude
local activeUprightDot = activeLowerTorso.CFrame.UpVector:Dot(Vector3.yAxis)
local activePelvisHeight = activeLowerTorso.Position.Y
print(string.format("[PHYSICS TEST] Active on-foot drive: distance=%.2f steps=%d force=%.1f speed=%.2f upright=%.3f pelvisY=%.2f",
    activeMoveDistance, activeStepCount, activeDriveForce, activePelvisSpeed,
    activeUprightDot, activePelvisHeight))
expect(activeUprightDot > 0.6,
    "Active on-foot controller left the character collapsed instead of standing upright")
expect(activePelvisHeight > 2.2,
    "Active on-foot controller left the pelvis at seated/crawling height")
expect(activeMoveDistance > 0.75,
    "Production active controller did not translate the ragdoll under player movement input")
expect(activeStepCount > 0,
    "Production active controller did not produce any alternating planted foot steps")

-- The production controller must not attach locomotion forces to either arm.
local activeArmNames = {
    LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
    RightUpperArm = true, RightLowerArm = true, RightHand = true,
}
for _, item in ipairs(activeRig:GetDescendants()) do
    if item:IsA("VectorForce") and item.Name == "MW_ActiveBodyDrive" then
        local drivenBody = item.Parent
        expect(not activeArmNames[drivenBody.Name],
            "Active locomotion force was attached to floppy arm part " .. drivenBody.Name)
    end
end
local activeLeftUpperArm = activeRig:FindFirstChild("LeftUpperArm")
local activeLeftHand = activeRig:FindFirstChild("LeftHand")
local activeTorso = activeRig:FindFirstChild("UpperTorso")
expect(activeLeftUpperArm and activeLeftHand and activeTorso,
    "Active rig is missing passive-arm test parts")
local passiveArmResponse = measureLimbResponse(
    activeTorso, activeLeftUpperArm, activeLeftHand, Vector3.new(0, 0.8, -70))
print(string.format("[PHYSICS TEST] Active-mode passive arm response: %.2f degrees", passiveArmResponse))
expect(passiveArmResponse > 5,
    "Arm failed to swing independently while active locomotion was running")

local activeJumpAccepted = ragdollBridge:Invoke("activeJump", activeRig)
print("[PHYSICS TEST] Active jump accepted while grounded: " .. tostring(activeJumpAccepted))
expect(activeJumpAccepted == true,
    "Production active controller rejected jump despite a grounded foot probe")

-- Verify balance recovery on a separate fresh rig so locomotion/jump
-- impulses cannot contaminate the recovery measurement.
local recoveryDescription = Instance.new("HumanoidDescription")
local recoveryRig = Players:CreateHumanoidModelFromDescriptionAsync(
    recoveryDescription, Enum.HumanoidRigType.R15)
recoveryDescription:Destroy()
expect(recoveryRig ~= nil, "Roblox Engine failed to generate a recovery test rig")
recoveryRig.Name = "MadWheelRecoveryPhysicsTestRig"
recoveryRig.Parent = Workspace
recoveryRig:PivotTo(CFrame.new(0, 8, 35) * CFrame.Angles(0, 0, math.rad(80)))
local recoveryLowerTorso = recoveryRig:FindFirstChild("LowerTorso")
expect(recoveryLowerTorso ~= nil, "Recovery test rig is missing LowerTorso")
expect(ragdollBridge:Invoke("ragdoll", recoveryRig) == true,
    "Production ragdoll conversion failed for the recovery test rig")
local recoveryStarted = ragdollBridge:Invoke("activeStart", recoveryRig)
expect(recoveryStarted == true, "Active balance controller refused the tipped recovery rig")
local recoveryStartDot = recoveryLowerTorso.CFrame.UpVector:Dot(Vector3.yAxis)
task.wait(1.5)
local recoveryEndDot = recoveryLowerTorso.CFrame.UpVector:Dot(Vector3.yAxis)
print(string.format("[PHYSICS TEST] Active balance recovery: upright dot %.3f -> %.3f",
    recoveryStartDot, recoveryEndDot))
expect(recoveryEndDot > recoveryStartDot + 0.2 and recoveryEndDot > 0.5,
    "Active balance controller did not recover the tipped torso toward an upright posture")
expect(ragdollBridge:Invoke("activeStop", recoveryRig, "passive") == true,
    "Recovery controller did not stop cleanly")
recoveryRig:Destroy()

local activeStopped = ragdollBridge:Invoke("activeStop", activeRig, "passive")
expect(activeStopped == true, "Active controller did not stop cleanly")
expect(activeRig:GetAttribute("MadWheelRagdollMode") == "passive",
    "Stopping active control did not restore passive mode")
expect(activeRig:GetAttribute("MadWheelRagdoll") == true,
    "Stopping active control unexpectedly removed the physical ragdoll")
for _, item in ipairs(activeRig:GetDescendants()) do
    if item.Name == "MW_ActivePelvisDrive" or item.Name == "MW_ActiveBodyDrive"
        or item.Name == "MW_ActiveFootStepGuide"
        or item.Name == "MW_ActiveImperfectBalance"
        or item.Name == "MW_ActiveBalanceWobble" or item.Name == "MW_ActiveRightingTorque" then
        error("[PHYSICS TEST FAILED] Active actuator survived Stop(): " .. item.Name)
    end
end
print(string.format("[PHYSICS TEST] Active ragdoll lifecycle passed: distance=%.2f steps=%d jump=%s",
    activeMoveDistance, activeStepCount, tostring(activeJumpAccepted)))
activeRig:Destroy()

print(string.format("[PHYSICS TEST PASS] AJU=%d Motor6D=%d activeSockets=%d collidableParts=%d arm=%.2f leg=%.2f head=%.2f",
    animationCount, motorCount, activeSockets, physicalParts, armResponse, legResponse, headResponse))

rig:Destroy()
floor:Destroy()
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
-- Runs inside Roblox Engine through Open Cloud against an unpublished saved place version.
-- This is a runtime physics test, not a source-text/static assertion.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")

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
    impulsePart:ApplyImpulse(impulse * impulsePart.AssemblyMass)
    task.wait(0.65)
    return relativeAngleDegrees(referencePart, movingPart, before)
end

local serverFolder = ServerScriptService:WaitForChild("MadWheelServer", 10)
expect(serverFolder ~= nil, "MadWheelServer folder missing from built place")
local RagdollController = require(serverFolder:WaitForChild("RagdollController", 10))

local physicsProbe = Instance.new("Part")
physicsProbe.Name = "EnginePhysicsProbe"
physicsProbe.Anchored = false
physicsProbe.CanCollide = false
physicsProbe.Position = Vector3.new(40, 30, 0)
physicsProbe.Parent = Workspace
local probeStartY = physicsProbe.Position.Y
physicsProbe:ApplyImpulse(Vector3.new(0, physicsProbe.AssemblyMass * 100, 0))
task.wait(0.5)
print(string.format("[PHYSICS TEST] Free-part engine probe: dy=%.3f velocity=%.3f running=%s",
    physicsProbe.Position.Y - probeStartY, physicsProbe.AssemblyLinearVelocity.Magnitude,
    tostring(game:GetService("RunService"):IsRunning())))
physicsProbe:Destroy()

local floor = Instance.new("Part")
floor.Name = "PhysicsTestFloor"
floor.Anchored = true
floor.Size = Vector3.new(160, 4, 160)
floor.Position = Vector3.new(0, -2, 0)
floor.Material = Enum.Material.Concrete
floor.Parent = Workspace

local description = Instance.new("HumanoidDescription")
local rig = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
description:Destroy()
expect(rig ~= nil, "Roblox Engine failed to generate an R15 test character")
rig.Name = "MadWheelPhysicsTestRig"
rig.Parent = Workspace
rig:PivotTo(CFrame.new(0, 12, 0))

local humanoid = rig:FindFirstChildOfClass("Humanoid")
local root = rig:FindFirstChild("HumanoidRootPart")
local torso = rig:FindFirstChild("UpperTorso")
local leftUpperArm = rig:FindFirstChild("LeftUpperArm")
local leftHand = rig:FindFirstChild("LeftHand")
local lowerTorso = rig:FindFirstChild("LowerTorso")
local rightLowerLeg = rig:FindFirstChild("RightLowerLeg")
local rightFoot = rig:FindFirstChild("RightFoot")
local head = rig:FindFirstChild("Head")

expect(humanoid and root and torso and leftUpperArm and leftHand and lowerTorso and rightLowerLeg and rightFoot and head,
    "Generated R15 rig is missing required body parts")

local animationCount, motorCount, socketCount = 0, 0, 0
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("AnimationConstraint") then animationCount += 1 end
    if item:IsA("Motor6D") then motorCount += 1 end
    if item:IsA("BallSocketConstraint") then socketCount += 1 end
end
print(string.format("[PHYSICS TEST] Generated rig: AJU=%d Motor6D=%d BallSocket=%d", animationCount, motorCount, socketCount))
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("AnimationConstraint") then
        local a0 = item.Attachment0
        local a1 = item.Attachment1
        print(string.format("[PHYSICS TEST] AJU %s kinematic=%s force=%g torque=%g A0=%s/%s A1=%s/%s",
            item.Name, tostring(item.IsKinematic), item.MaxForce, item.MaxTorque,
            a0 and a0.Name or "nil", a0 and a0.Parent.Name or "nil",
            a1 and a1.Name or "nil", a1 and a1.Parent.Name or "nil"))
    elseif item:IsA("BallSocketConstraint") then
        local a0 = item.Attachment0
        local a1 = item.Attachment1
        print(string.format("[PHYSICS TEST] SOCKET %s A0=%s/%s A1=%s/%s",
            item.Name, a0 and a0.Name or "nil", a0 and a0.Parent.Name or "nil",
            a1 and a1.Name or "nil", a1 and a1.Parent.Name or "nil"))
    end
end

local activated = RagdollController.EnableRagdoll(rig)
expect(activated == true, "EnableRagdoll returned false")
expect(rig:GetAttribute("MadWheelRagdoll") == true, "Ragdoll ready attribute was not set")
local stateAfterActivation = humanoid:GetState()
print("[PHYSICS TEST] Humanoid state after activation: " .. tostring(stateAfterActivation) .. " | RagdollEnabled=" .. tostring(humanoid:GetStateEnabled(Enum.HumanoidStateType.Ragdoll)))
expect(not humanoid:GetStateEnabled(Enum.HumanoidStateType.GettingUp), "GettingUp remained enabled")

local activeSockets, physicalParts = 0, 0
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BallSocketConstraint") and item.Enabled then activeSockets += 1 end
    if item:IsA("BasePart") and item ~= root and not item:FindFirstAncestorOfClass("Accessory") and item.CanCollide then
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
expect(activeSockets >= 6, "Too few active BallSocketConstraints: " .. activeSockets)
expect(physicalParts >= 6, "Too few collidable body parts: " .. physicalParts)

task.wait(0.8)
local armResponse = measureLimbResponse(torso, leftUpperArm, leftHand, Vector3.new(0, 0.8, -32))
local legResponse = measureLimbResponse(lowerTorso, rightLowerLeg, rightFoot, Vector3.new(0, 0.8, 32))
local headResponse = measureLimbResponse(torso, head, head, Vector3.new(28, 0, 0))

print(string.format("[PHYSICS TEST] Relative articulation: arm=%.2f deg leg=%.2f deg head=%.2f deg | velocities hand=%.2f foot=%.2f head=%.2f",
    armResponse, legResponse, headResponse, leftHand.AssemblyLinearVelocity.Magnitude, rightFoot.AssemblyLinearVelocity.Magnitude, head.AssemblyLinearVelocity.Magnitude))
expect(armResponse > 2, "Arm did not articulate independently under impulse")
expect(legResponse > 2, "Leg did not articulate independently under impulse")
expect(headResponse > 2, "Head did not articulate independently under impulse")

local minY = math.huge
for _, item in ipairs(rig:GetDescendants()) do
    if item:IsA("BasePart") and item.CanCollide and not item:FindFirstAncestorOfClass("Accessory") then
        minY = math.min(minY, item.Position.Y - item.Size.Y * 0.5)
    end
end
print(string.format("[PHYSICS TEST] Lowest collidable body point: %.2f", minY))
expect(minY > -2.5, "Ragdoll body fell through the test floor")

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
}
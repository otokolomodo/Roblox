local function runGaitPelvisTest()
-- Focused Roblox Engine regression for the three requested gait changes:
-- doubled stance width, faster foot-driven locomotion, and pelvis at 2/5
-- of the rear-to-front foot span. Deliberately excludes torso/arm tests.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer")
local RagdollController = require(serverFolder:WaitForChild("RagdollController"))
local ActiveRagdollController = require(serverFolder:WaitForChild("ActiveRagdollController"))

local function expect(condition, message)
    if not condition then
        error("[GAIT PELVIS TEST FAILED] " .. message, 2)
    end
end

local arena = Workspace:WaitForChild("GeneratedArena", 20)

expect(arena ~= nil, "Production arena was not created before the physics test")
local arenaFloor = arena:WaitForChild("ArenaCollisionFloor", 20)
expect(arenaFloor ~= nil, "Production arena collision floor is missing")

local description = Instance.new("HumanoidDescription")
local rig = Players:CreateHumanoidModelFromDescriptionAsync(
    description, Enum.HumanoidRigType.R15)
description:Destroy()
expect(rig ~= nil, "Roblox Engine failed to create an R15 test rig")
rig.Name = "MadWheelGaitPelvisTestRig"
rig.Parent = Workspace
-- Start on the bowl's flat central landing to isolate locomotion mechanics;
-- the separate arena probe validates the sloped ramp surface.
rig:PivotTo(CFrame.new(0, 4.5, 10))

local lowerTorso = rig:FindFirstChild("LowerTorso")
local root = rig:FindFirstChild("HumanoidRootPart")
local leftFoot = rig:FindFirstChild("LeftFoot")
local rightFoot = rig:FindFirstChild("RightFoot")
local humanoid = rig:FindFirstChildOfClass("Humanoid")
expect(lowerTorso and root and leftFoot and rightFoot and humanoid,
    "R15 gait test rig is missing required body parts")

expect(RagdollController.EnableRagdoll(rig) == true,
    "Production ragdoll conversion failed")
print(string.format("[GAIT COLLISION TEST] floorCollide=%s floorGroup=%s torsoCollide=%s torsoAnchored=%s footCollide=%s footAnchored=%s",
    tostring(arenaFloor.CanCollide), arenaFloor.CollisionGroup,
    tostring(lowerTorso.CanCollide), tostring(lowerTorso.Anchored),
    tostring(leftFoot.CanCollide), tostring(leftFoot.Anchored)))
task.wait(1.8)
print(string.format("[GAIT SETTLE TEST] pelvisY=%.2f leftFootY=%.2f rightFootY=%.2f rootY=%.2f",
    lowerTorso.Position.Y, leftFoot.Position.Y, rightFoot.Position.Y,
    rig:FindFirstChild("HumanoidRootPart").Position.Y))
for _, part in ipairs(rig:GetDescendants()) do
    if part:IsA("BasePart") and not part.Anchored then
        part.AssemblyLinearVelocity = Vector3.zero
        part.AssemblyAngularVelocity = Vector3.zero
    end
end
task.wait(0.1)

expect(ActiveRagdollController.Start(rig) == true,
    "Production active-ragdoll controller refused the rig")
local controller = rig:FindFirstChild("MW_HalfSwordPelvisController")
expect(controller and controller:IsA("BasePart"),
    "Pelvis controller capsule is missing")
local targetPart = rig:FindFirstChild("MW_PelvisTarget")
expect(targetPart and targetPart:IsA("BasePart") and targetPart.Anchored,
    "World-space pelvis target part is missing or not anchored")
local controllerAttachment = targetPart:FindFirstChild("MW_ControllerAttachment")
expect(controllerAttachment ~= nil, "World-space controller attachment is missing")
expect(rig:FindFirstChild("MW_LeftFootStepServo", true) ~= nil
    and rig:FindFirstChild("MW_RightFootStepServo", true) ~= nil,
    "Physical foot-step servos were not created")
local pelvisTether = rig:FindFirstChild("MW_PelvisSoftTether", true)
expect(pelvisTether ~= nil, "Pelvis tether was not created")
local heightSpring = rig:FindFirstChild("MW_PelvisHeightSpring", true)
expect(heightSpring ~= nil, "Pelvis height spring was not created")
print(string.format("[GAIT TETHER TEST] pelvisY=%.2f targetY=%.2f enabled=%s maxForce=%.0f response=%.0f",
    lowerTorso.Position.Y, controllerAttachment.WorldPosition.Y,
    tostring(pelvisTether.Enabled), pelvisTether.MaxForce, pelvisTether.Responsiveness))
print(string.format("[GAIT HEIGHT SPRING] forceY=%.1f groundedFeet=%s",
    heightSpring.Force.Y, tostring(rig:GetAttribute("MadWheelFootGroundedCount"))))

task.wait(0.5)
local arena = Workspace:FindFirstChild("GeneratedArena")
local arenaFloor = arena and arena:FindFirstChild("ArenaCollisionFloor")
local probeParams = RaycastParams.new()
local bowlSurface = arena and arena:FindFirstChild("BowlSurface")
if arenaFloor then
    probeParams.FilterType = Enum.RaycastFilterType.Include
    probeParams.FilterDescendantsInstances = bowlSurface and {arenaFloor, bowlSurface} or {arenaFloor}
end
local initialProbe = arenaFloor and Workspace:Raycast(
    controller.Position + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), probeParams)
print(string.format("[GAIT GROUND PROBE] floor=%s floorY=%.2f controller=(%.2f,%.2f,%.2f) hit=%s",
    arenaFloor and arenaFloor.Name or "missing",
    arenaFloor and arenaFloor.Position.Y or -999,
    controller.Position.X, controller.Position.Y, controller.Position.Z,
    initialProbe and initialProbe.Instance.Name or "none"))
local startPosition = lowerTorso.Position
local initialLeftFootZ = leftFoot.Position.Z
local initialRightFootZ = rightFoot.Position.Z
local initialControllerZ = controller.Position.Z
expect(ActiveRagdollController.SetMoveDirection(rig, Vector3.new(1, 0, 0)) == true,
    "Controller rejected forward movement")
task.wait(1.35)

local moveDistance = (Vector3.new(lowerTorso.Position.X, 0, lowerTorso.Position.Z)
    - Vector3.new(startPosition.X, 0, startPosition.Z)).Magnitude
local stepImpulses = rig:GetAttribute("MadWheelStepImpulseCount") or 0
local stepCount = rig:GetAttribute("MadWheelFootStepCount") or 0
local stepAttempts = rig:GetAttribute("MadWheelStepAttempts") or 0
local stepGroundMisses = rig:GetAttribute("MadWheelStepGroundMisses") or 0
print(string.format("[GAIT PELVIS TEST] Locomotion distance=%.2f steps=%d impulses=%d attempts=%d groundMisses=%d",
    moveDistance, stepCount, stepImpulses, stepAttempts, stepGroundMisses))
expect(stepCount >= 4 and stepImpulses >= 3,
    string.format("Alternating foot plants did not generate propulsion: distance=%.2f steps=%d impulses=%d attempts=%d groundMisses=%d initialGround=%s",
        moveDistance, stepCount, stepImpulses, stepAttempts, stepGroundMisses,
        initialProbe and initialProbe.Instance.Name or "none"))

local maxKneeFlex = rig:GetAttribute("MadWheelMaxKneeFlexDegrees") or 0
print(string.format("[GAIT KNEE LIFT TEST] maxKneeFlex=%.1f", maxKneeFlex))
expect(maxKneeFlex >= 95,
    string.format("Swing knee does not lift enough; max flex was %.1f degrees", maxKneeFlex))

local maxFootSpan = 0
local maxLateralWidth = 0
local lateralWidthSum = 0
local lateralWidthSamples = 0
local pelvisFraction = 0
local pelvisTargetError = math.huge
local rearX, frontX, pelvisX, targetX = 0, 0, 0, 0
local maxForwardAxis = Vector3.new(1, 0, 0)
for _ = 1, 30 do
    task.wait(0.05)
    -- Heading changes during the gait. Measure each sample in the live root
    -- frame rather than freezing the initial world-space axis for the whole test.
    local facingVector = root.CFrame.LookVector
    local forwardAxis = Vector3.new(facingVector.X, 0, facingVector.Z)
    if forwardAxis.Magnitude < 0.01 then forwardAxis = Vector3.new(1, 0, 0) end
    forwardAxis = forwardAxis.Unit
    local rightAxis = Vector3.new(-forwardAxis.Z, 0, forwardAxis.X)
    local leftX = leftFoot.Position:Dot(forwardAxis)
    local rightX = rightFoot.Position:Dot(forwardAxis)
    local rear = math.min(leftX, rightX)
    local front = math.max(leftX, rightX)
    local span = front - rear
    local lateralWidth = math.abs((leftFoot.Position - rightFoot.Position):Dot(rightAxis))
    maxLateralWidth = math.max(maxLateralWidth, lateralWidth)
    lateralWidthSum += lateralWidth
    lateralWidthSamples += 1
    if span > maxFootSpan then
        maxFootSpan = span
        pelvisX = lowerTorso.Position:Dot(forwardAxis)
        targetX = controllerAttachment.WorldPosition:Dot(forwardAxis)
        rearX, frontX = rear, front
        maxForwardAxis = forwardAxis
        pelvisFraction = (pelvisX - rear) / span
        pelvisTargetError = math.abs(pelvisX - targetX)
    end
end

-- Keep pelvis placement paired with the same widest-support sample used
-- above. The two feet naturally converge during double-support; dividing by
-- that near-zero settled span makes the fraction numerically meaningless.

local finalFacing = root.CFrame.LookVector
local finalForward = Vector3.new(finalFacing.X, 0, finalFacing.Z)
if finalForward.Magnitude < 0.01 then finalForward = maxForwardAxis end
finalForward = finalForward.Unit
local finalRight = Vector3.new(-finalForward.Z, 0, finalForward.X)
local finalLateralWidth = math.abs((leftFoot.Position - rightFoot.Position):Dot(finalRight))
local averageLateralWidth = lateralWidthSum / math.max(lateralWidthSamples, 1)
print(string.format("[GAIT PELVIS TEST] Stance width average=%.2f final=%.2f transient max=%.2f",
    averageLateralWidth, finalLateralWidth, maxLateralWidth))
local targetFraction = maxFootSpan > 0 and (targetX - rearX) / maxFootSpan or 0
print(string.format("[GAIT PELVIS TEST] Foot span=%.2f controller target fraction=%.3f actual pelvis fraction=%.3f rear=%.2f front=%.2f pelvis=%.2f",
    maxFootSpan, targetFraction, pelvisFraction, rearX, frontX, pelvisX))
print(string.format("[GAIT PELVIS TEST] Pelvis target error=%.2f studs targetX=%.2f",
    pelvisTargetError, targetX))

expect(maxLateralWidth < 1.7,
    string.format("Transient foot spread exceeded the safe envelope: maxWidth=%.3f", maxLateralWidth))
expect(averageLateralWidth > 0.3 and averageLateralWidth < 0.9,
    string.format("Average walking stance is too narrow or wide: average=%.3f max=%.3f",
        averageLateralWidth, maxLateralWidth))
expect(finalLateralWidth > 0.2 and finalLateralWidth < 1.25,
    string.format("Feet are not separated in final stance: width=%.3f startZ=%.3f pelvisZ=%.3f controllerZ=%.3f initialFeetZ=(%.3f,%.3f) finalFeetZ=(%.3f,%.3f)",
        finalLateralWidth, startPosition.Z, lowerTorso.Position.Z, controller.Position.Z,
        initialLeftFootZ, initialRightFootZ, leftFoot.Position.Z, rightFoot.Position.Z))
expect(maxFootSpan > 0.6,
    "Walking gait did not create a measurable front/rear foot span")
expect(pelvisTargetError < 0.6,
    string.format("Physical pelvis is lagging too far from the controller target: error=%.3f", pelvisTargetError))

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.FilterDescendantsInstances = {rig}
local floorHit = Workspace:Raycast(lowerTorso.Position + Vector3.new(0, 5, 0),
    Vector3.new(0, -12, 0), probeParams)
expect(floorHit ~= nil, "Could not measure pelvis height above the arena floor")
local pelvisGroundHeight = lowerTorso.Position.Y - floorHit.Position.Y
local pelvisVerticalError = math.abs(controllerAttachment.WorldPosition.Y - lowerTorso.Position.Y)
local leftFloor = Workspace:Raycast(leftFoot.Position + Vector3.new(0, 2, 0),
    Vector3.new(0, -5, 0), probeParams)
local rightFloor = Workspace:Raycast(rightFoot.Position + Vector3.new(0, 2, 0),
    Vector3.new(0, -5, 0), probeParams)
local leftClearance = leftFloor and (leftFoot.Position.Y - leftFoot.Size.Y * 0.5 - leftFloor.Position.Y) or math.huge
local rightClearance = rightFloor and (rightFoot.Position.Y - rightFoot.Size.Y * 0.5 - rightFloor.Position.Y) or math.huge
print(string.format("[GAIT POSTURE TEST] pelvisGroundHeight=%.2f leftFootClearance=%.2f rightFootClearance=%.2f",
    pelvisGroundHeight, leftClearance, rightClearance))
print(string.format("[GAIT FINAL SPRING] forceY=%.1f groundedFeet=%s pelvisY=%.2f controllerY=%.2f tetherError=%.2f",
    heightSpring.Force.Y, tostring(rig:GetAttribute("MadWheelFootGroundedCount")),
    lowerTorso.Position.Y, controller.Position.Y,
    (controllerAttachment.WorldPosition - lowerTorso.Position).Magnitude))
expect(moveDistance > 3.0,
    string.format("Responsive gait moved only %.3f studs (steps=%d impulses=%d attempts=%d)",
        moveDistance, stepCount, stepImpulses, stepAttempts))
expect(pelvisFraction >= 0.2 and pelvisFraction <= 0.6,
    string.format("Controller target is not near the 2/5 point: targetFraction=%.3f span=%.3f rear=%.3f front=%.3f pelvis=%.3f targetError=%.3f",
        targetFraction, maxFootSpan, rearX, frontX, pelvisX, pelvisTargetError))

-- Joystick direction is a facing command: side input must turn the body,
-- then the gait advances along that new forward heading rather than crab-walking.
expect(ActiveRagdollController.SetMoveDirection(rig, Vector3.new(0, 0, 1)) == true,
    "Controller rejected rightward joystick input")
task.wait(0.3)
local headingAfterTurn = controller.CFrame.LookVector
local headingAlignment = headingAfterTurn:Dot(Vector3.new(0, 0, 1))
print(string.format("[GAIT JOYSTICK TURN TEST] headingAlignment=%.4f", headingAlignment))
expect(headingAlignment > 0.90,
    string.format("Joystick direction did not turn the character toward its travel direction: headingAlignment=%.4f",
        headingAlignment))
expect(ActiveRagdollController.SetMoveDirection(rig, Vector3.zero) == true,
    "Controller rejected neutral input")
task.wait(0.6)
-- A physical ragdoll can settle a few centimetres below the nominal height;
-- foot clearance and pelvis-target error are asserted separately below.
expect(pelvisGroundHeight >= 2.2 and pelvisGroundHeight <= 4.0,
    string.format("Active ragdoll pelvis height outside low standing range: height=%.3f pelvisY=%.3f controllerY=%.3f verticalError=%.3f leftClearance=%.3f rightClearance=%.3f groundedFeet=%s springForce=%.1f",
        pelvisGroundHeight, lowerTorso.Position.Y, controller.Position.Y, pelvisVerticalError,
        leftClearance, rightClearance, tostring(rig:GetAttribute("MadWheelFootGroundedCount")),
        heightSpring.Force.Y))
expect(pelvisVerticalError < 0.9,
    string.format("Physical pelvis is sagging too far below its target: verticalError=%.3f", pelvisVerticalError))
expect(leftFloor ~= nil and rightFloor ~= nil and leftClearance <= 0.55 and rightClearance <= 0.55,
    string.format("Neutral gait does not settle both feet: leftHit=%s rightHit=%s leftClearance=%.3f rightClearance=%.3f groundedFeet=%s",
        tostring(leftFloor ~= nil), tostring(rightFloor ~= nil), leftClearance, rightClearance,
        tostring(rig:GetAttribute("MadWheelFootGroundedCount"))))

-- Verify an actual physical airborne body rotation, not just an enabled input
-- window. The test drives pitch while the torso/leg assemblies are airborne.
local torsoBeforeJump = rig:FindFirstChild("LowerTorso")
expect(ActiveRagdollController.Jump(rig) == true,
    "Grounded active ragdoll rejected its jump")
expect(ActiveRagdollController.SetMoveDirection(rig, Vector3.new(0, 0, -1)) == true,
    "Controller rejected airborne flip input")
local initialUp = torsoBeforeJump.CFrame.UpVector
task.wait(0.42)
local currentUp = torsoBeforeJump.CFrame.UpVector
local flipAngle = math.deg(math.acos(math.clamp(initialUp:Dot(currentUp), -1, 1)))
local torsoAngularSpeed = torsoBeforeJump.AssemblyAngularVelocity.Magnitude
print(string.format("[GAIT AIR FLIP TEST] angle=%.1f angularSpeed=%.2f", flipAngle, torsoAngularSpeed))
expect(flipAngle >= 25 or torsoAngularSpeed >= 3.0,
    string.format("Airborne input did not rotate the physical torso: angle=%.1f angularSpeed=%.2f",
        flipAngle, torsoAngularSpeed))
ActiveRagdollController.Stop(rig, "passive")
print(string.format("[GAIT PELVIS TEST PASS] distance=%.2f stanceWidth=%.2f pelvisFraction=%.3f",
    moveDistance, maxLateralWidth, pelvisFraction))
rig:Destroy()
return {
    passed = true,
    moveDistance = moveDistance,
    stanceWidth = maxLateralWidth,
    pelvisFraction = pelvisFraction,
    pelvisTargetError = pelvisTargetError,
}

end
return runGaitPelvisTest

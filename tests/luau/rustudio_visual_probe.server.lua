local Workspace = game:GetService("Workspace")
local arena = Workspace:WaitForChild("GeneratedArena", 10)
assert(arena, "[BOWL TEST FAIL] GeneratedArena was not created")
local bowl = arena:WaitForChild("BowlSurface", 10)
assert(bowl, "[BOWL TEST FAIL] BowlSurface was not created")
local rampCount, rimCount = 0, 0
for _, item in ipairs(bowl:GetChildren()) do
    if item:IsA("WedgePart") and item.Name:match("^BowlRamp_") then rampCount += 1 end
    if item:IsA("Part") and item.Name:match("^BowlRim_") then rimCount += 1 end
end
assert(rampCount >= 288, "[BOWL TEST FAIL] Missing radial ramp segments: " .. rampCount)
assert(rimCount >= 48, "[BOWL TEST FAIL] Missing perimeter guard segments: " .. rimCount)
assert(not bowl:FindFirstChild("BowlRim"), "[BOWL TEST FAIL] Solid cylinder cap blocks the bowl")
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {bowl}
params.RespectCanCollide = true
local hit = Workspace:Raycast(Vector3.new(60, 50, 0), Vector3.new(0, -60, 0), params)
assert(hit and hit.Instance:IsDescendantOf(bowl), "[BOWL TEST FAIL] Vehicle surface raycast missed the bowl")
local expectedHeight = 24 * ((60 - 18) / (100 - 18)) ^ 2
assert(math.abs(hit.Position.Y - expectedHeight) < 4,
    string.format("[BOWL TEST FAIL] Surface height %.2f differs from profile %.2f", hit.Position.Y, expectedHeight))
print(string.format("[BOWL TEST PASS] ramps=%d rim=%d sampleY=%.2f profileY=%.2f",
    rampCount, rimCount, hit.Position.Y, expectedHeight))

local server = game:GetService("ServerScriptService"):WaitForChild("MadWheelServer")
local ArenaBowl = require(server:WaitForChild("ArenaBowl"))
local VehicleDefinitions = require(server:WaitForChild("VehicleDefinitions"))
local VehicleFactory = require(server:WaitForChild("VehicleFactory"))
local previewDriver = {
    UserId = 987654321,
    SetAttribute = function() end,
}
local dumpsterConfig = VehicleDefinitions.get("TrashCan")
local vehicleSpawn = CFrame.new(28, ArenaBowl.SurfaceHeight(28) + dumpsterConfig.SeatOffsetY, 0)
local vehicle, driveSeat = VehicleFactory.create(
    previewDriver, vehicleSpawn, dumpsterConfig, false)
assert(vehicle and vehicle.Parent == Workspace, "[VEHICLE TEST FAIL] VehicleFactory did not spawn the dumpster")
assert(driveSeat and driveSeat:IsA("VehicleSeat"), "[VEHICLE TEST FAIL] Missing Raycer DriveSeat")
local wheels = vehicle:FindFirstChild("Wheels")
local body = vehicle:FindFirstChild("Body")
assert(wheels and wheels:FindFirstChild("FL") and wheels:FindFirstChild("FR")
    and wheels:FindFirstChild("RL") and wheels:FindFirstChild("RR"),
    "[VEHICLE TEST FAIL] Raycer wheel layout is incomplete")
assert(body and body:FindFirstChild("#Hull"), "[VEHICLE TEST FAIL] Raycer collision hull is missing")
assert(vehicle:HasTag("Raycer"), "[VEHICLE TEST FAIL] Vehicle was not registered with Raycer")
local wheelParams = RaycastParams.new()
wheelParams.FilterType = Enum.RaycastFilterType.Include
wheelParams.FilterDescendantsInstances = {bowl}
wheelParams.RespectCanCollide = true
for _, wheelName in ipairs({"FL", "FR", "RL", "RR"}) do
    local wheel = wheels:FindFirstChild(wheelName)
    local ground = Workspace:Raycast(wheel.Position + Vector3.new(0, 5, 0),
        Vector3.new(0, -10, 0), wheelParams)
    assert(ground and ground.Instance:IsDescendantOf(bowl),
        string.format("[VEHICLE TEST FAIL] Wheel %s cannot reach bowl: wheelY=%.2f", wheelName, wheel.Position.Y))
    assert(math.abs((wheel.Position.Y - ground.Position.Y) - wheel.Size.Y * 0.5) < 0.55,
        string.format("[VEHICLE TEST FAIL] Wheel %s is not seated on ramp: wheelY=%.2f groundY=%.2f radius=%.2f",
            wheelName, wheel.Position.Y, ground.Position.Y, wheel.Size.Y * 0.5))
end
print("[VEHICLE TEST PASS] Dumpster chassis, four grounded wheels, collision hull and Raycer tag verified")

local Players = game:GetService("Players")
local RagdollController = require(server:WaitForChild("RagdollController"))
local description = Instance.new("HumanoidDescription")
local driverRig = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
description:Destroy()
assert(driverRig, "[MOUNT TEST FAIL] Could not create driver rig")
driverRig.Name = "MadWheelMountProbe"
driverRig.Parent = Workspace
driverRig:PivotTo(vehicle:GetPivot() + Vector3.new(0, 2.5, 0))
local driverHumanoid = driverRig:FindFirstChildOfClass("Humanoid")
assert(driverHumanoid, "[MOUNT TEST FAIL] Driver Humanoid is missing")
driveSeat:Sit(driverHumanoid)
task.wait(0.35)
assert(driveSeat.Occupant == driverHumanoid,
    "[MOUNT TEST FAIL] VehicleSeat could not attach an intact driver")
assert(RagdollController.EnableRagdoll(driverRig),
    "[MOUNT TEST FAIL] Could not convert the seated driver into a physical ragdoll")
task.wait(0.35)
assert(driveSeat.Occupant == driverHumanoid,
    "[MOUNT TEST FAIL] Ragdoll activation released the driver from the seat")
print("[MOUNT TEST PASS] Driver seats first, then stays attached through ragdoll activation")

-- Breakable-bone contract: a fractured limb must lose its physical joints,
-- while a crushed skull must kill the character immediately.
local ActiveRagdollController = require(server:WaitForChild("ActiveRagdollController"))
local function enabledSocketTouches(character, bodyPart)
    for _, item in ipairs(character:GetDescendants()) do
        if item:IsA("BallSocketConstraint") and item.Enabled then
            local a0, a1 = item.Attachment0, item.Attachment1
            if (a0 and a0.Parent == bodyPart) or (a1 and a1.Parent == bodyPart) then
                return true
            end
        end
    end
    return false
end
for _, boneName in ipairs({
    "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
    "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg",
}) do
    local segment = driverRig:FindFirstChild(boneName)
    assert(segment and segment:IsA("BasePart"),
        "[BONE TEST FAIL] R15 segment is missing: " .. boneName)
    assert(enabledSocketTouches(driverRig, segment),
        "[BONE TEST FAIL] Segment has no enabled physical joint before fracture: " .. boneName)
    assert(ActiveRagdollController.FractureBone(driverRig, boneName),
        "[BONE TEST FAIL] Segment fracture was rejected: " .. boneName)
    assert(segment:GetAttribute("MadWheelBoneBroken") == true,
        "[BONE TEST FAIL] Segment fracture state was not recorded: " .. boneName)
    assert(not enabledSocketTouches(driverRig, segment),
        "[BONE TEST FAIL] Broken segment remains connected by an enabled physical joint: " .. boneName)
end
assert(ActiveRagdollController.FractureBone(driverRig, "Head"),
    "[BONE TEST FAIL] Skull fracture was rejected")
assert(driverHumanoid.Health <= 0,
    "[BONE TEST FAIL] Crushed skull did not kill the character immediately")
print("[BONE TEST PASS] All eight limb segments physically detach; crushed skull is fatal")
driverRig:Destroy()
vehicle:Destroy()

-- Every roster vehicle must construct the same working Raycer chassis and
-- place all four wheels against the bowl before any vehicle-specific tuning.
for _, vehicleKey in ipairs(VehicleDefinitions.Names) do
    local config = VehicleDefinitions.get(vehicleKey)
    local radius = 28
    local position = Vector3.new(radius, ArenaBowl.SurfaceHeight(radius) + config.SeatOffsetY, 0)
    local normal = ArenaBowl.SurfaceNormalAt(position.X, position.Z)
    local forward = Vector3.new(-1, 0, 0)
    forward = forward - normal * forward:Dot(normal)
    local spawn = CFrame.lookAt(position, position + forward.Unit, normal)
    local testVehicle, testSeat = VehicleFactory.create(previewDriver, spawn, config, false)
    assert(testVehicle and testVehicle.Parent == Workspace,
        "[ROSTER TEST FAIL] Vehicle failed to spawn: " .. vehicleKey)
    assert(testSeat and testVehicle.PrimaryPart == testSeat,
        "[ROSTER TEST FAIL] VehicleSeat/PrimaryPart missing: " .. vehicleKey)
    assert(testVehicle:HasTag("Raycer"),
        "[ROSTER TEST FAIL] Raycer tag missing: " .. vehicleKey)
    local testBody = testVehicle:FindFirstChild("Body")
    assert(testBody and testBody:FindFirstChild("#Hull"),
        "[ROSTER TEST FAIL] Collision hull missing: " .. vehicleKey)
    local testWheels = testVehicle:FindFirstChild("Wheels")
    assert(testWheels, "[ROSTER TEST FAIL] Wheel folder missing: " .. vehicleKey)
    for _, wheelName in ipairs({"FL", "FR", "RL", "RR"}) do
        local wheel = testWheels:FindFirstChild(wheelName)
        assert(wheel, "[ROSTER TEST FAIL] " .. vehicleKey .. " missing wheel " .. wheelName)
        assert(wheel:FindFirstChild("Suspension") ~= nil,
            "[ROSTER TEST FAIL] " .. vehicleKey .. " wheel " .. wheelName .. " has no Raycer suspension motor")
        if vehicleKey ~= "SittingCloset" then
            local visibleWheelBound = false
            for _, visualPart in ipairs(testBody:GetDescendants()) do
                if visualPart:IsA("BasePart") then
                    local visualJoint = visualPart:FindFirstChild("MW_SpinningWheelVisual")
                    if visualJoint and visualJoint:IsA("WeldConstraint")
                        and (visualJoint.Part0 == wheel or visualJoint.Part1 == wheel) then
                        visibleWheelBound = true
                        break
                    end
                end
            end
            assert(visibleWheelBound,
                "[ROSTER TEST FAIL] " .. vehicleKey .. " visible wheel " .. wheelName .. " does not follow suspension spin")
        end
        local wheelNormal = ArenaBowl.SurfaceNormalAt(wheel.Position.X, wheel.Position.Z)
        local ground = Workspace:Raycast(wheel.Position + wheelNormal * 5,
            -wheelNormal * 10, wheelParams)
        assert(ground and ground.Instance:IsDescendantOf(bowl),
            "[ROSTER TEST FAIL] " .. vehicleKey .. " wheel " .. wheelName .. " cannot reach bowl")
        local normalGap = (wheel.Position - ground.Position):Dot(ground.Normal)
        local radiusError = normalGap - wheel.Size.Y * 0.5
        assert(math.abs(radiusError) < 0.65 and ground.Normal:Dot(wheelNormal) > 0.9,
            string.format("[ROSTER TEST FAIL] %s wheel %s not seated: error=%.3f",
                vehicleKey, wheelName, radiusError))
    end
    assert(testSeat.AssemblyMass > 0,
        "[ROSTER TEST FAIL] " .. vehicleKey .. " chassis has no physical mass")
    print(string.format("[ROSTER TEST PASS] %s four wheels grounded mass=%.1f",
        config.DisplayName, testSeat.AssemblyMass))
    VehicleFactory.destroy(testVehicle)
end
print("[ROSTER TEST PASS] all six vehicles construct with grounded Raycer chassis")

local Players = game:GetService("Players")

local function watchCharacter(player, character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end
    print(string.format("[RUSTUDIO HEALTH] attached player=%s character=%s health=%.1f max=%.1f state=%s",
        player.Name, character.Name, humanoid.Health, humanoid.MaxHealth, tostring(humanoid:GetState())))
    humanoid.HealthChanged:Connect(function(health)
        local body = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
        local pos = body and body.Position or Vector3.zero
        print(string.format("[RUSTUDIO HEALTH] changed player=%s health=%.2f body=(%.2f,%.2f,%.2f)",
            player.Name, health, pos.X, pos.Y, pos.Z))
    end)
    humanoid.Died:Connect(function()
        local body = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
        local pos = body and body.Position or Vector3.zero
        print(string.format("[RUSTUDIO HEALTH] DIED player=%s body=(%.2f,%.2f,%.2f) radial=%.2f",
            player.Name, pos.X, pos.Y, pos.Z, Vector3.new(pos.X, 0, pos.Z).Magnitude))
    end)
end

for _, player in ipairs(Players:GetPlayers()) do
    if player.Character then watchCharacter(player, player.Character) end
    player.CharacterAdded:Connect(function(character) watchCharacter(player, character) end)
end
Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function(character) watchCharacter(player, character) end)
end)

local function partState(character, name)
    local part = character:FindFirstChild(name)
    if not part or not part:IsA("BasePart") then return "missing" end
    local p = part.Position
    local v = part.AssemblyLinearVelocity
    return string.format("p=(%.2f,%.2f,%.2f) v=(%.2f,%.2f,%.2f)",
        p.X, p.Y, p.Z, v.X, v.Y, v.Z)
end

for _, player in ipairs(Players:GetPlayers()) do
    local character = player.Character
    if not character then
        print("[RUSTUDIO PROBE] " .. player.Name .. " has no Character")
        continue
    end

    local counts = {Motor6D = 0, BallSocketConstraint = 0, AnimationConstraint = 0,
        AlignPosition = 0, AlignOrientation = 0}
    for _, object in ipairs(character:GetDescendants()) do
        if counts[object.ClassName] ~= nil then
            counts[object.ClassName] += 1
        end
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    print(string.format(
        "[RUSTUDIO PROBE] player=%s ragdoll=%s mode=%s motors=%d sockets=%d animationJoints=%d alignPos=%d alignOri=%d footSteps=%s impulses=%s groundedFeet=%s torsoLean=%s swayPeak=%s controllerGrounded=%s humanoidState=%s platformStand=%s",
        player.Name,
        tostring(character:GetAttribute("MadWheelRagdoll")),
        tostring(character:GetAttribute("MadWheelRagdollMode")),
        counts.Motor6D, counts.BallSocketConstraint, counts.AnimationConstraint,
        counts.AlignPosition, counts.AlignOrientation,
        tostring(character:GetAttribute("MadWheelFootStepCount")),
        tostring(character:GetAttribute("MadWheelStepImpulseCount")),
        tostring(character:GetAttribute("MadWheelFootGroundedCount")),
        tostring(character:GetAttribute("MadWheelTorsoForwardLeanDegrees")),
        tostring(character:GetAttribute("MadWheelTorsoSwayPeakDegrees")),
        tostring(character:GetAttribute("MadWheelControllerGrounded")),
        humanoid and tostring(humanoid:GetState()) or "missing",
        humanoid and tostring(humanoid.PlatformStand) or "missing"
    ))
    print("[RUSTUDIO PROBE] Head " .. partState(character, "Head"))
    print("[RUSTUDIO PROBE] UpperTorso " .. partState(character, "UpperTorso"))
    print("[RUSTUDIO PROBE] LowerTorso " .. partState(character, "LowerTorso"))
    print("[RUSTUDIO PROBE] LeftFoot " .. partState(character, "LeftFoot"))
    print("[RUSTUDIO PROBE] RightFoot " .. partState(character, "RightFoot"))
end

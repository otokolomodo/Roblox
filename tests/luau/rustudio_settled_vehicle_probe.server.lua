local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local player = Players:GetPlayers()[1]
assert(player and player.Character, "[LIVE GAMEPLAY FAIL] Player character missing at settled-wheel probe")
local character = player.Character
local humanoid = character:FindFirstChildOfClass("Humanoid")
local vehicle = Workspace:FindFirstChild("MadWheelVehicle_" .. player.UserId)
local seat = vehicle and vehicle:FindFirstChild("DriveSeat")
assert(humanoid and vehicle and seat and seat.Occupant == humanoid and humanoid.SeatPart == seat,
    "[LIVE GAMEPLAY FAIL] Player left the vehicle before the settled-wheel probe")
local torso = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
local anchor = torso and torso:FindFirstChild("MW_MountedTorsoAnchor")
local torsoAttachment = torso and torso:FindFirstChild("MW_MountedTorsoAttachment")
local seatAttachment = seat:FindFirstChild("MW_MountedSeatAttachment")
assert(anchor and anchor.Enabled and torsoAttachment and seatAttachment,
    "[LIVE GAMEPLAY FAIL] Player mounted torso tether is missing after steering")
local mountOffset = (torsoAttachment.WorldPosition - seatAttachment.WorldPosition).Magnitude
assert(mountOffset < 2.0,
    string.format("[LIVE GAMEPLAY FAIL] Player torso drifted from seat after steering: %.2f", mountOffset))

local serverFolder = game:GetService("ServerScriptService"):WaitForChild("MadWheelServer")
local ArenaBowl = require(serverFolder:WaitForChild("ArenaBowl"))
local arena = Workspace:FindFirstChild("GeneratedArena")
local bowl = arena and arena:FindFirstChild("BowlSurface")
assert(bowl, "[LIVE GAMEPLAY FAIL] Bowl surface missing at settled-wheel probe")
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {bowl}
params.RespectCanCollide = true
local wheels = vehicle:FindFirstChild("Wheels")
assert(wheels, "[LIVE GAMEPLAY FAIL] Player vehicle wheel folder missing after steering")
for _, name in ipairs({"FL", "FR", "RL", "RR"}) do
    local wheel = wheels:FindFirstChild(name)
    assert(wheel and wheel.Transparency >= 0.99,
        "[LIVE GAMEPLAY FAIL] Missing or visible physics wheel proxy: " .. name)
    local normal = ArenaBowl.SurfaceNormalAt(wheel.Position.X, wheel.Position.Z)
    local ground = Workspace:Raycast(wheel.Position + normal * 5, -normal * 10, params)
    assert(ground, "[LIVE GAMEPLAY FAIL] Settled wheel lost bowl ground: " .. name)
    local gap = (wheel.Position - ground.Position):Dot(ground.Normal)
    local radius = wheel.Size.Y * 0.5
    warn(string.format("[SETTLED WHEEL] %s gap=%.3f radius=%.3f error=%.3f speed=%.2f",
        name, gap, radius, gap - radius, seat.AssemblyLinearVelocity.Magnitude))
    assert(math.abs(gap - radius) < 0.65,
        string.format("[LIVE GAMEPLAY FAIL] Settled wheel is not planted: %s error=%.3f", name, gap - radius))
end
print("[SETTLED WHEEL PASS] Four wheels remained planted after throttle, reverse and steering")

local DamageController = require(serverFolder:WaitForChild("DamageController"))
for _, attribute in ipairs({
    "VehicleMass", "VehicleTopSpeed", "VehicleAcceleration", "VehicleBraking",
    "VehicleSteering", "VehicleGrip", "VehicleStability", "VehicleImpactResistance",
}) do
    assert(type(vehicle:GetAttribute(attribute)) == "number",
        "[LIVE GAMEPLAY FAIL] Vehicle stat attribute is missing: " .. attribute)
end
local playerDurability = vehicle:GetAttribute("Durability")
assert(type(playerDurability) == "number", "[LIVE GAMEPLAY FAIL] Player vehicle durability is missing")
local dentablePart
for _, part in ipairs(vehicle:GetDescendants()) do
    if part:IsA("BasePart") then
        local name = string.lower(part.Name)
        if string.find(name, "wall") or string.find(name, "deck") or string.find(name, "door")
            or string.find(name, "cabin") or string.find(name, "cushion") or string.find(name, "lid") then
            dentablePart = part
            break
        end
    end
end
assert(dentablePart, "[LIVE GAMEPLAY FAIL] No structural vehicle panel is available for deformation test")
local originalPanelSize = dentablePart:GetAttribute("MW_OriginalSize") or dentablePart.Size
DamageController.DamageVehicle(vehicle, playerDurability * 0.5)
assert((vehicle:GetAttribute("MW_DamageVisualStage") or 0) >= 2
    and dentablePart.Size ~= originalPanelSize,
    "[LIVE GAMEPLAY FAIL] Vehicle durability damage did not produce visible panel dents")
DamageController.DamageVehicle(vehicle, playerDurability + 1)
task.wait(0.25)
assert(vehicle.Parent == nil and humanoid.Health > 0
    and character:GetAttribute("MadWheelRagdollMode") == "active"
    and character:GetAttribute("MadWheelMountedSecure") == false
    and character:FindFirstChild("MW_HalfSwordPelvisController"),
    "[LIVE GAMEPLAY FAIL] Destroyed player vehicle did not release a surviving active-ragdoll driver")

local botFolder = arena:FindFirstChild("MadWheelBots")
local botVehicle
for _, candidate in ipairs(botFolder:GetChildren()) do
    if candidate:IsA("Model") and candidate:GetAttribute("IsMadWheelBot") == true then
        botVehicle = candidate
        break
    end
end
local botSeat = botVehicle and botVehicle:FindFirstChild("DriveSeat")
local botHumanoid = botSeat and botSeat.Occupant
local botCharacter = botHumanoid and botHumanoid.Parent
local botDurability = botVehicle and botVehicle:GetAttribute("Durability")
assert(type(botDurability) == "number" and botHumanoid and botCharacter,
    "[LIVE GAMEPLAY FAIL] Bot vehicle destruction test could not find a mounted driver")
DamageController.DamageVehicle(botVehicle, botDurability + 1)
task.wait(0.25)
assert(botVehicle.Parent == nil and botHumanoid.Health > 0
    and botCharacter:GetAttribute("MadWheelRagdollMode") == "active"
    and botCharacter:GetAttribute("MadWheelMountedSecure") == false
    and botCharacter:FindFirstChild("MW_HalfSwordPelvisController"),
    "[LIVE GAMEPLAY FAIL] Destroyed bot vehicle did not release a surviving active-ragdoll driver")
print("[VEHICLE DESTRUCTION PASS] Player and bot drivers survived vehicle destruction and entered active ragdoll")

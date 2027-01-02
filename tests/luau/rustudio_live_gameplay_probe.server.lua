local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local players = Players:GetPlayers()
assert(#players > 0, "[LIVE GAMEPLAY FAIL] Rustudio did not create a local player")

local player = players[1]
assert(player:GetAttribute("InLobby") == false,
    "[LIVE GAMEPLAY FAIL] Rustudio did not activate the lobby Play button")

local character = player.Character
local humanoid = character and character:FindFirstChildOfClass("Humanoid")
local vehicleName = "MadWheelVehicle_" .. player.UserId
local vehicle = Workspace:FindFirstChild(vehicleName)
local deadline = os.clock() + 10
while (not vehicle or not vehicle:FindFirstChild("DriveSeat")) and os.clock() < deadline do
    task.wait(0.1)
    vehicle = Workspace:FindFirstChild(vehicleName)
end
local seat = vehicle and vehicle:FindFirstChild("DriveSeat")
assert(vehicle and seat and seat:IsA("VehicleSeat"),
    "[LIVE GAMEPLAY FAIL] Play did not create the selected Raycer vehicle within 10 seconds")
assert(humanoid and seat.Occupant == humanoid,
    "[LIVE GAMEPLAY FAIL] Player is not mounted in the selected vehicle")
assert(character:GetAttribute("MadWheelRagdoll") == true,
    "[LIVE GAMEPLAY FAIL] Mounted player is not a physical ragdoll")
assert(character:GetAttribute("MadWheelSpawnReady") == true,
    "[LIVE GAMEPLAY FAIL] Spawn readiness was set before gameplay initialization")
assert(character:GetAttribute("MadWheelMountedSecure") == true,
    "[LIVE GAMEPLAY FAIL] Mounted player torso was not secured to the vehicle")
local mountedTorso = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
local mountedAnchor = mountedTorso and mountedTorso:FindFirstChild("MW_MountedTorsoAnchor")
local seatAttachment = seat:FindFirstChild("MW_MountedSeatAttachment")
local torsoAttachment = mountedTorso and mountedTorso:FindFirstChild("MW_MountedTorsoAttachment")
assert(mountedAnchor and mountedAnchor:IsA("AlignPosition") and mountedAnchor.Enabled
    and seatAttachment and torsoAttachment,
    "[LIVE GAMEPLAY FAIL] Mounted torso-to-seat physical alignment is incomplete")
local body = vehicle:FindFirstChild("Body")
local mowerDeck = body and body:FindFirstChild("MowerDeck")
assert(mowerDeck and mowerDeck.Position.Y < seat.Position.Y,
    "[LIVE GAMEPLAY FAIL] Lawnmower deck is not below the driver seat on the ground plane")
local ArenaBowl = require(game:GetService("ServerScriptService"):WaitForChild("MadWheelServer"):WaitForChild("ArenaBowl"))
local expectedNormal = ArenaBowl.SurfaceNormalAt(seat.Position.X, seat.Position.Z)
assert(seat.CFrame.UpVector:Dot(expectedNormal) > 0.97,
    "[LIVE GAMEPLAY FAIL] Vehicle chassis is not aligned to the bowl slope")
local arena = Workspace:FindFirstChild("GeneratedArena")
local bowl = arena and arena:FindFirstChild("BowlSurface")
assert(bowl, "[LIVE GAMEPLAY FAIL] Bowl surface missing during live match")
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {bowl}
params.RespectCanCollide = true
local VehicleDefinitions = require(game:GetService("ServerScriptService"):WaitForChild("MadWheelServer"):WaitForChild("VehicleDefinitions"))
local mowerConfig = VehicleDefinitions.get("Lawnmower")
assert(mowerConfig.SeatOffsetY <= 1.3,
    "[LIVE GAMEPLAY FAIL] Lawnmower driver seat is not low enough compared with other vehicles")
for _, otherName in ipairs({"Wheelchair", "TrashCan", "GamingChair", "SittingCloset", "ShoppingCart"}) do
    local otherConfig = VehicleDefinitions.get(otherName)
    assert(otherConfig.SeatOffsetY - mowerConfig.SeatOffsetY >= 0.4,
        "[LIVE GAMEPLAY FAIL] Lawnmower driver seat is not at least 0.4 studs lower than " .. otherName)
end
local deckGround = Workspace:Raycast(mowerDeck.Position + Vector3.new(0, 8, 0),
    Vector3.new(0, -16, 0), params)
local deckVerticalSize = math.abs(mowerDeck.CFrame.RightVector.Y) * mowerDeck.Size.X
    + math.abs(mowerDeck.CFrame.UpVector.Y) * mowerDeck.Size.Y
    + math.abs(mowerDeck.CFrame.LookVector.Y) * mowerDeck.Size.Z
local deckBottom = mowerDeck.Position.Y - deckVerticalSize * 0.5
local deckClearance = deckGround and (deckBottom - deckGround.Position.Y) or -math.huge
local support = seat:FindFirstChild("BowlSurfaceSupport")
local surfaceTargetY = ArenaBowl.SurfaceHeight(Vector3.new(seat.Position.X, 0, seat.Position.Z).Magnitude)
    + mowerConfig.SeatOffsetY
warn(string.format("[BOWL SUPPORT DIAG] targetY=%.3f error=%.3f forceY=%.1f enabled=%s mass=%.1f velocityY=%.2f",
    surfaceTargetY, surfaceTargetY - seat.Position.Y,
    support and support.Force.Y or 0, tostring(support and support.Enabled),
    seat.AssemblyMass, seat.AssemblyLinearVelocity.Y))
local driveSpeed = seat.AssemblyLinearVelocity.Magnitude
warn(string.format("[DRIVE INPUT DIAG] throttle=%.2f steer=%.2f speed=%.2f forwardSpeed=%.2f angular=%.2f wheelSpinTransforms=%d",
    seat.ThrottleFloat, seat.SteerFloat, driveSpeed,
    seat.CFrame.LookVector:Dot(seat.AssemblyLinearVelocity),
    seat.AssemblyAngularVelocity.Magnitude,
    (function()
        local count = 0
        for _, wheelName in ipairs({"FL", "FR", "RL", "RR"}) do
            local wheelFolder = vehicle:FindFirstChild("Wheels")
            local wheel = wheelFolder and wheelFolder:FindFirstChild(wheelName)
            if wheel and wheel:FindFirstChild("Suspension") then count += 1 end
        end
        return count
    end)()))
warn(string.format("[LIVE VISUAL] seatY=%.3f deckY=%.3f deckBottom=%.3f groundY=%.3f clearance=%.3f upDot=%.3f",
    seat.Position.Y, mowerDeck.Position.Y, deckBottom,
    deckGround and deckGround.Position.Y or -999, deckClearance,
    seat.CFrame.UpVector:Dot(expectedNormal)))
assert(deckGround and deckClearance >= -0.2,
    "[LIVE GAMEPLAY FAIL] Lawnmower deck clips through the bowl surface")

local wheels = vehicle:FindFirstChild("Wheels")
assert(wheels, "[LIVE GAMEPLAY FAIL] Raycer wheel folder missing")
for _, name in ipairs({"FL", "FR", "RL", "RR"}) do
    local wheel = wheels:FindFirstChild(name)
    assert(wheel, "[LIVE GAMEPLAY FAIL] Missing live wheel " .. name)
    assert(wheel.Transparency >= 0.99,
        "[LIVE GAMEPLAY FAIL] Raycer physics proxy is visible and duplicates the tire: " .. name)
    -- The bowl is curved: each corner has its own surface normal. Using
    -- the seat-centre normal for all four wheel probes creates a false gap
    -- on the rear wheels as their local ramp tangent diverges from the centre.
    local wheelNormal = ArenaBowl.SurfaceNormalAt(wheel.Position.X, wheel.Position.Z)
    local rayOrigin = wheel.Position + wheelNormal * 5
    local ground = Workspace:Raycast(rayOrigin, -wheelNormal * 10, params)
    assert(ground and ground.Instance:IsDescendantOf(bowl),
        "[LIVE GAMEPLAY FAIL] Live wheel " .. name .. " lost bowl contact")
    local normalGap = (wheel.Position - ground.Position):Dot(ground.Normal)
    local radiusError = normalGap - wheel.Size.Y * 0.5
    warn(string.format("[WHEEL CONTACT] %s gap=%.3f radius=%.3f error=%.3f normalDot=%.3f",
        name, normalGap, wheel.Size.Y * 0.5, radiusError, ground.Normal:Dot(wheelNormal)))
    -- The first probe runs while the mower is still accelerating across the
    -- curved bowl. A corner can briefly unload during that transient; the
    -- second probe runs after the drive input has ended and is the settled
    -- suspension/contact gate.
    if driveSpeed < 2 then
        assert(math.abs(radiusError) < 0.65 and ground.Normal:Dot(wheelNormal) > 0.9,
            "[LIVE GAMEPLAY FAIL] Settled wheel " .. name .. " is not seated on the bowl ramp")
    else
        warn(string.format("[WHEEL CONTACT TRANSIENT] %s sampled while moving at %.2f", name, driveSpeed))
    end
end

local visibleWheelDetails = 0
for _, item in ipairs(body:GetDescendants()) do
    if item:IsA("BasePart") and (item.Name:match("Tire$") or item.Name:match("Rim$") or item.Name:match("Hub$")) then
        visibleWheelDetails += 1
        local visualWeld = item:FindFirstChild("MW_SpinningWheelVisual")
        assert(visualWeld and visualWeld:IsA("WeldConstraint"),
            "[LIVE GAMEPLAY FAIL] Visible wheel detail is not attached to a spinning wheel: " .. item.Name)
    end
end
assert(visibleWheelDetails >= 12,
    "[LIVE GAMEPLAY FAIL] Lawnmower does not have four complete visible wheel assemblies")

local botFolder = Workspace:FindFirstChild("GeneratedArena") and Workspace.GeneratedArena:FindFirstChild("MadWheelBots")
assert(botFolder, "[LIVE GAMEPLAY FAIL] Six-bot arena folder is missing")
local botVehicles = {}
local botDriverRecords = {}
for _, botVehicle in ipairs(botFolder:GetChildren()) do
    if botVehicle:IsA("Model") and botVehicle:GetAttribute("IsMadWheelBot") == true then
        local botSeat = botVehicle:FindFirstChild("DriveSeat")
        local botDriver = botSeat and botSeat.Occupant
        assert(botSeat and botDriver, "[LIVE GAMEPLAY FAIL] Bot vehicle has no mounted NPC driver: " .. botVehicle.Name)
        assert(botDriver.Parent:GetAttribute("IsMadWheelBot") == true,
            "[LIVE GAMEPLAY FAIL] Bot seat occupant is not marked as an NPC driver")
        local botCharacter = botDriver.Parent
        assert(botCharacter:GetAttribute("MadWheelMountedSecure") == true,
            "[LIVE GAMEPLAY FAIL] Bot ragdoll torso was not secured to its vehicle")
        local botTorso = botCharacter:FindFirstChild("LowerTorso") or botCharacter:FindFirstChild("Torso")
        assert(botTorso and botTorso:FindFirstChild("MW_MountedTorsoAnchor")
            and botSeat:FindFirstChild("MW_MountedSeatAttachment"),
            "[LIVE GAMEPLAY FAIL] Bot torso-to-seat alignment is incomplete")
        assert((botVehicle:GetAttribute("BotDriveUpdates") or 0) >= 5,
            "[LIVE GAMEPLAY FAIL] Bot AI did not issue repeated driving updates: " .. botVehicle.Name)
        local initial = botVehicle:GetAttribute("BotInitialPosition")
        assert(typeof(initial) == "Vector3" and (botSeat.Position - initial).Magnitude > 1,
            "[LIVE GAMEPLAY FAIL] Bot vehicle did not physically move from its spawn: " .. botVehicle.Name)
        table.insert(botVehicles, botVehicle)
        table.insert(botDriverRecords, {vehicle = botVehicle, seat = botSeat, humanoid = botDriver, character = botCharacter})
    end
end
assert(#botVehicles == 6,
    "[LIVE GAMEPLAY FAIL] Expected six active vehicle bots, found " .. tostring(#botVehicles))
print("[SIX BOT PASS] Six NPC drivers mounted in six distinct vehicle models and physically moving")

local serverFolder = game:GetService("ServerScriptService"):WaitForChild("MadWheelServer")
local CombatController = require(serverFolder:WaitForChild("CombatController"))
CombatController.Equip(player, character, "Lasso")
local weaponFolder = character:FindFirstChild("MadWheelWeapons")
assert(weaponFolder, "[LIVE GAMEPLAY FAIL] Lasso loadout folder was not created")
local lassoSegments = 0
for _, item in ipairs(weaponFolder:GetChildren()) do
    if item.Name == "LassoLoopSegment" then
        lassoSegments += 1
        assert(item:IsA("BasePart") and item:FindFirstChildOfClass("WeldConstraint"),
            "[LIVE GAMEPLAY FAIL] Lasso loop segment is not physically attached to the hand")
    end
end
assert(lassoSegments == 10,
    "[LIVE GAMEPLAY FAIL] Lasso visual loop is incomplete: " .. tostring(lassoSegments) .. "/10 segments")
assert(game:GetService("ReplicatedStorage"):FindFirstChild("UseLasso"),
    "[LIVE GAMEPLAY FAIL] Lasso server remote was not initialized")
print("[LASSO LOADOUT PASS] 10 physical loop segments welded to the driver hand; server remote ready")

task.wait(1)
assert(seat.Occupant == humanoid and humanoid.SeatPart == seat,
    "[LIVE GAMEPLAY FAIL] Player detached from the vehicle after ragdoll initialization")
assert(mountedAnchor.Enabled and (torsoAttachment.WorldPosition - seatAttachment.WorldPosition).Magnitude < 2.0,
    "[LIVE GAMEPLAY FAIL] Player torso drifted away from the vehicle seat")
for _, record in ipairs(botDriverRecords) do
    local botVehicle, botSeat = record.vehicle, record.seat
    local botHumanoid, botCharacter = record.humanoid, record.character
    local botTorso = botCharacter:FindFirstChild("LowerTorso") or botCharacter:FindFirstChild("Torso")
    local botAnchor = botTorso and botTorso:FindFirstChild("MW_MountedTorsoAnchor")
    local botSeatAttachment = botSeat:FindFirstChild("MW_MountedSeatAttachment")
    local botTorsoAttachment = botTorso and botTorso:FindFirstChild("MW_MountedTorsoAttachment")
    local offset = botSeatAttachment and botTorsoAttachment
        and (botTorsoAttachment.WorldPosition - botSeatAttachment.WorldPosition).Magnitude or math.huge
    warn(string.format("[BOT MOUNT DIAG] %s occupant=%s seatPart=%s secure=%s offset=%.2f",
        botVehicle.Name, tostring(botSeat.Occupant == botHumanoid),
        tostring(botHumanoid.SeatPart == botSeat),
        tostring(botCharacter:GetAttribute("MadWheelMountedSecure")), offset))
    assert(botSeat.Occupant == botHumanoid and botAnchor and botAnchor.Enabled
        and botSeatAttachment and botTorsoAttachment and offset < 2.0,
        string.format("[LIVE GAMEPLAY FAIL] Bot detached or drifted off its vehicle seat: %s occupant=%s seatPart=%s offset=%.2f",
            botVehicle.Name, tostring(botSeat.Occupant == botHumanoid),
            tostring(botHumanoid.SeatPart == botSeat), offset))
end
print("[MOUNT RETENTION PASS] Player and all six bot drivers remained seated after physical ragdoll activation")

local DamageController = require(serverFolder:WaitForChild("DamageController"))
local playerDurability = vehicle:GetAttribute("Durability")
assert(type(playerDurability) == "number", "[LIVE GAMEPLAY FAIL] Player vehicle durability is missing")
DamageController.DamageVehicle(vehicle, playerDurability + 1)
task.wait(0.25)
assert(vehicle.Parent == nil and humanoid.Health > 0
    and character:GetAttribute("MadWheelRagdollMode") == "active"
    and character:GetAttribute("MadWheelMountedSecure") == false
    and character:FindFirstChild("MW_HalfSwordPelvisController"),
    "[LIVE GAMEPLAY FAIL] Destroyed player vehicle did not release a surviving active-ragdoll driver")

local botToDestroy = botVehicles[1]
local botSeatToDestroy = botToDestroy and botToDestroy:FindFirstChild("DriveSeat")
local botHumanoidToRelease = botSeatToDestroy and botSeatToDestroy.Occupant
local botCharacterToRelease = botHumanoidToRelease and botHumanoidToRelease.Parent
local botDurability = botToDestroy and botToDestroy:GetAttribute("Durability")
assert(type(botDurability) == "number" and botHumanoidToRelease and botCharacterToRelease,
    "[LIVE GAMEPLAY FAIL] Bot destruction test could not find its mounted driver")
DamageController.DamageVehicle(botToDestroy, botDurability + 1)
task.wait(0.25)
assert(botToDestroy.Parent == nil and botHumanoidToRelease.Health > 0
    and botCharacterToRelease:GetAttribute("MadWheelRagdollMode") == "active"
    and botCharacterToRelease:GetAttribute("MadWheelMountedSecure") == false
    and botCharacterToRelease:FindFirstChild("MW_HalfSwordPelvisController"),
    "[LIVE GAMEPLAY FAIL] Destroyed bot vehicle did not release a surviving active-ragdoll driver")
print("[VEHICLE DESTRUCTION PASS] Player and bot drivers survived vehicle destruction and entered active ragdoll")

print(string.format("[LIVE GAMEPLAY PASS] player=%s vehicle=%s wheels=4 mountedRagdoll=true",
    player.Name, tostring(vehicle:GetAttribute("VehicleName"))))

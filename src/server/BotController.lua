-- Six server-authoritative NPC drivers, each using one MadWheel vehicle.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local ArenaBowl = require(script.Parent.ArenaBowl)
local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local VehicleFactory = require(script.Parent.VehicleFactory)
local RagdollController = require(script.Parent.RagdollController)
local DamageController = require(script.Parent.DamageController)

local BotController = {}
local BOT_COUNT = 6
local ORBIT_RADIUS = 54
local TARGET_SPEED = 24
local DRIVE_INTERVAL = 0.12

local function makeDriverProxy(index)
    local proxy = {UserId = -9000 - index, Name = "MadWheelBot" .. index, DisplayName = "Bot " .. index}
    function proxy:SetAttribute() end
    return proxy
end

local function createBotCharacter(index, spawnCFrame)
    local description = Instance.new("HumanoidDescription")
    local ok, character = pcall(function()
        return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
    end)
    description:Destroy()
    if not ok or not character then
        warn("[MadWheel Bots] Could not create driver " .. index .. ": " .. tostring(character))
        return nil
    end
    character.Name = "MadWheelBotDriver" .. index
    character:SetAttribute("IsMadWheelBot", true)
    character:SetAttribute("DriverUserId", -9000 - index)
    character.Parent = Workspace
    character:PivotTo(spawnCFrame)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.BreakJointsOnDeath = false
        humanoid.RequiresNeck = false
        humanoid.MaxHealth = 100
        humanoid.Health = 100
    end
    return character, humanoid
end

local function makeSpawnCFrame(angle, config)
    local position = Vector3.new(math.cos(angle) * ORBIT_RADIUS, 0, math.sin(angle) * ORBIT_RADIUS)
    position = Vector3.new(position.X, ArenaBowl.SurfaceHeight(ORBIT_RADIUS) + config.SeatOffsetY, position.Z)
    local normal = ArenaBowl.SurfaceNormalAt(position.X, position.Z)
    local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
    tangent -= normal * tangent:Dot(normal)
    if tangent.Magnitude < 0.01 then tangent = Vector3.new(0, 0, -1) end
    return CFrame.lookAt(position, position + tangent.Unit, normal)
end

local function driveBot(record, deltaTime)
    local vehicle = record.vehicle
    local chassis = vehicle and vehicle.PrimaryPart
    if not chassis or not chassis.Parent or not record.character.Parent then return end
    if not record.humanoid or record.humanoid.Health <= 0 then return end

    local position = chassis.Position
    local radius = Vector3.new(position.X, 0, position.Z).Magnitude
    if radius >= 98.5 or position.Y < -8 then
        record.humanoid.Health = 0
        return
    end
    local angle = math.atan2(position.Z, position.X)
    local targetAngle = angle + record.orbitDirection * 0.58
    local target = Vector3.new(
        math.cos(targetAngle) * ORBIT_RADIUS,
        ArenaBowl.SurfaceHeight(ORBIT_RADIUS) + record.config.SeatOffsetY,
        math.sin(targetAngle) * ORBIT_RADIUS
    )
    local normal = ArenaBowl.SurfaceNormalAt(position.X, position.Z)
    local desired = target - position
    desired -= normal * desired:Dot(normal)
    if desired.Magnitude < 0.1 then return end
    desired = desired.Unit

    local forward = chassis.CFrame.LookVector
    forward -= normal * forward:Dot(normal)
    if forward.Magnitude < 0.01 then forward = desired end
    forward = forward.Unit

    vehicle:SetAttribute("BotDriveUpdates", (vehicle:GetAttribute("BotDriveUpdates") or 0) + 1)

    local mass = chassis.AssemblyMass
    if mass <= 0 or mass == math.huge then return end
    local forwardSpeed = chassis.AssemblyLinearVelocity:Dot(desired)
    local acceleration = math.clamp((TARGET_SPEED - forwardSpeed) * 1.8, -18, 32)
    chassis:ApplyImpulse(desired * mass * acceleration * deltaTime)

    local yawError = math.atan2(normal:Dot(forward:Cross(desired)), forward:Dot(desired))
    chassis:ApplyAngularImpulse(normal * mass * math.clamp(yawError * 2.2, -1.8, 1.8) * deltaTime * 2.4)

    -- Correct toward the target orbit: inside the ring pushes outward,
    -- outside the ring pushes inward. The old inward*radialError sign did the
    -- opposite and accelerated bots off the bowl toward the elimination rim.
    local radialError = ORBIT_RADIUS - radius
    local radial = Vector3.new(position.X, 0, position.Z)
    if math.abs(radialError) > 4 and radial.Magnitude > 0.01 then
        chassis:ApplyImpulse(radial.Unit * radialError * 0.7 * mass * deltaTime)
    end
end

function BotController.Init(arena)
    if Workspace:GetAttribute("MadWheelBotsInitialized") then return end
    Workspace:SetAttribute("MadWheelBotsInitialized", true)
    assert(#VehicleDefinitions.Names == BOT_COUNT,
        "MadWheel requires exactly six vehicle definitions for its six arena bots")

    local folder = Instance.new("Folder")
    folder.Name = "MadWheelBots"
    folder.Parent = arena
    local records = {}

    for index, vehicleName in ipairs(VehicleDefinitions.Names) do
        local config = VehicleDefinitions.get(vehicleName)
        local angle = (index - 1) * (2 * math.pi / BOT_COUNT)
        local proxy = makeDriverProxy(index)
        local vehicleOk, vehicle, seat = pcall(function()
            return VehicleFactory.create(proxy, makeSpawnCFrame(angle, config), config, false)
        end)
        if not vehicleOk or not vehicle or not seat then
            warn("[MadWheel Bots] Vehicle spawn failed for " .. vehicleName .. ": " .. tostring(vehicle))
            continue
        end
        vehicle.Name = "MadWheelBotVehicle_" .. vehicleName:gsub("%s+", "")
        vehicle:SetAttribute("IsMadWheelBot", true)
        vehicle:SetAttribute("BotInitialPosition", seat.Position)
        vehicle.Parent = folder

        local character, humanoid = createBotCharacter(index, seat.CFrame * CFrame.new(0, 2.25, 0))
        if not character or not humanoid then
            VehicleFactory.destroy(vehicle)
            if character then character:Destroy() end
            continue
        end
        local driverCharacter = Instance.new("ObjectValue")
        driverCharacter.Name = "DriverCharacter"
        driverCharacter.Value = character
        driverCharacter.Parent = vehicle

        -- NPCs can need several physics frames before VehicleSeat accepts
        -- their Humanoid. Retry the seat handshake before activating ragdoll.
        local mounted = false
        for _ = 1, 20 do
            if seat.Occupant == humanoid then
                mounted = true
                break
            end
            if seat.Occupant == nil then
                seat:Sit(humanoid)
                humanoid.Sit = true
            end
            RunService.Heartbeat:Wait()
        end
        if not mounted and seat.Occupant == humanoid then mounted = true end
        if not mounted then
            warn("[MadWheel Bots] Driver mount failed for " .. vehicleName
                .. " | occupant=" .. tostring(seat.Occupant)
                .. " | sit=" .. tostring(humanoid.Sit)
                .. " | seatDisabled=" .. tostring(seat.Disabled))
            VehicleFactory.destroy(vehicle)
            character:Destroy()
            continue
        end
        local ragdollEnabled = RagdollController.EnableRagdoll(character, seat.Occupant == humanoid and seat or nil)
        if ragdollEnabled then
            RagdollController.SecureMountedDriver(character, seat)
        end
        if not ragdollEnabled then
            warn("[MadWheel Bots] Ragdoll activation failed for " .. vehicleName)
            VehicleFactory.destroy(vehicle)
            character:Destroy()
            continue
        end

        character:SetAttribute("MadWheelRagdollMode", "passive")
        character:SetAttribute("MadWheelSpawnReady", true)
        DamageController.BindCharacter(character, arena)
        DamageController.BindVehicle(vehicle)
        local record = {
            vehicle = vehicle, character = character, humanoid = humanoid, config = config,
            orbitDirection = index % 2 == 0 and -1 or 1,
        }
        table.insert(records, record)

        humanoid.Died:Connect(function()
            VehicleFactory.destroy(vehicle)
            task.delay(3, function()
                if character.Parent then character:Destroy() end
            end)
        end)
        print("[MadWheel Bots] Mounted " .. vehicleName .. " bot " .. index)
    end

    local accumulator = 0
    RunService.Heartbeat:Connect(function(deltaTime)
        if not folder.Parent then return end
        accumulator += deltaTime
        if accumulator < DRIVE_INTERVAL then return end
        local step = math.min(accumulator, 0.25)
        accumulator = 0
        for _, record in ipairs(records) do driveBot(record, step) end
    end)
    print(string.format("[MadWheel Bots] %d/%d vehicle drivers initialized", #records, BOT_COUNT))
end

return BotController

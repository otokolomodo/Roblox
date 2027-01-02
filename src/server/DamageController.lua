-- Server-authoritative damage. Driver HP and vehicle durability are independent pools.
local Players = game:GetService("Players")
local VehicleFactory = require(script.Parent.VehicleFactory)
local RagdollController = require(script.Parent.RagdollController)
local ActiveRagdollController = require(script.Parent.ActiveRagdollController)

local DamageController = {}

local CONTACT_TO_BONE = {
    LeftHand = "LeftLowerArm",
    RightHand = "RightLowerArm",
    LeftFoot = "LeftLowerLeg",
    RightFoot = "RightLowerLeg",
}

function DamageController.FractureBone(character, contactPartName)
    local boneName = CONTACT_TO_BONE[contactPartName] or contactPartName
    local fractured = ActiveRagdollController.FractureBone(character, boneName)
    if fractured and boneName == "Head" then
        local player = Players:GetPlayerFromCharacter(character)
        if player then player:SetAttribute("DriverHP", 0) end
    end
    return fractured
end
local ImpactThreshold = 28
local lastHitAt = setmetatable({}, {__mode = "k"})
local lastVehicleHitAt = setmetatable({}, {__mode = "k"})
local lastWorldHitAt = setmetatable({}, {__mode = "k"})

local function effectiveCollisionMass(partA, partB)
    local rootA = partA.AssemblyRootPart or partA
    local rootB = partB.AssemblyRootPart or partB
    local massA = math.max(partA.AssemblyMass, 0.1)
    local massB = math.max(partB.AssemblyMass, 0.1)
    if rootA.Anchored and rootB.Anchored then return 0.1 end
    if rootA.Anchored then return massB end
    if rootB.Anchored then return massA end
    return (massA * massB) / (massA + massB)
end

function DamageController.DamageHumanoid(humanoid, amount)
    if humanoid and humanoid.Parent and humanoid.Health > 0 then
        humanoid:TakeDamage(math.max(0, amount))
        local player = Players:GetPlayerFromCharacter(humanoid.Parent)
        if player then player:SetAttribute("DriverHP", humanoid.Health) end
    end
end

function DamageController.DamageVehicle(vehicle, amount)
    if not vehicle or not vehicle.Parent then
        return
    end

    local durability = vehicle:GetAttribute("Durability")
    if type(durability) ~= "number" then
        return
    end

    local remaining = math.max(0, durability - math.max(0, amount))
    vehicle:SetAttribute("Durability", remaining)
    local maximum = vehicle:GetAttribute("MaxDurability") or durability
    VehicleFactory.ApplyDamageVisual(vehicle, 1 - remaining / math.max(maximum, 1))
    local driverId = vehicle:GetAttribute("DriverUserId")
    local driver = type(driverId) == "number" and driverId > 0 and Players:GetPlayerByUserId(driverId) or nil
    if driver then driver:SetAttribute("VehicleDurability", remaining) end
    if remaining <= 0 then
        if driver then driver:SetAttribute("VehicleDestroyed", true) end
        local driverReference = vehicle:FindFirstChild("DriverCharacter")
        local character = driver and driver.Character
            or (driverReference and driverReference:IsA("ObjectValue") and driverReference.Value)
        if character and character:IsA("Model") then
            character:SetAttribute("VehicleDestroyed", true)
        end
        -- Remove the seat tether before deleting the vehicle. Both players and
        -- NPC drivers survive vehicle destruction as an active on-foot ragdoll.
        if character and character.Parent then
            RagdollController.ReleaseMountedDriver(character)
        end
        VehicleFactory.destroy(vehicle)
        if character and character.Parent then
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health > 0 then
                ActiveRagdollController.Start(character)
                character:SetAttribute("MadWheelRagdollMode", "active")
            end
        end
    end
end

local function humanoidFromPart(part)
    local character = part and part:FindFirstAncestorOfClass("Model")
    return character and character:FindFirstChildOfClass("Humanoid"), character
end

function DamageController.BindCharacter(character, arenaFloor)
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
            part.Touched:Connect(function(otherPart)
                if not otherPart or not otherPart.Parent then
                    return
                end

                local humanoid = character:FindFirstChildOfClass("Humanoid")
                if not humanoid or humanoid.Health <= 0 then
                    return
                end

                local now = os.clock()
                if now - (lastHitAt[humanoid] or 0) < 0.45 then
                    return
                end

                local speed = (part.AssemblyLinearVelocity - otherPart.AssemblyLinearVelocity).Magnitude
                local otherModel = otherPart:FindFirstAncestorOfClass("Model")
                local isVehicle = otherModel and otherModel:GetAttribute("VehicleName") ~= nil
                local driver = Players:GetPlayerFromCharacter(character)
                local driverUserId = driver and driver.UserId or character:GetAttribute("DriverUserId")
                if otherModel == character then return end
                if isVehicle and driverUserId and otherModel:GetAttribute("DriverUserId") == driverUserId then
                    return -- Do not damage a driver for hitting their own chassis/wheels, including NPC bots.
                end
                local hitFloor = arenaFloor ~= nil and (otherPart == arenaFloor or otherPart:IsDescendantOf(arenaFloor))

                if (hitFloor or isVehicle) and speed >= ImpactThreshold then
                    lastHitAt[humanoid] = now
                    local effectiveMass = effectiveCollisionMass(part, otherPart)
                    local impactEnergy = 0.5 * effectiveMass * speed * speed
                    local severity = math.clamp((speed - ImpactThreshold) * 0.35
                        + impactEnergy / 1800, 5, 45)
                    if part.Name == "Head" then
                        severity *= 1.6
                    end
                    if speed >= ImpactThreshold * 1.5 then
                        DamageController.FractureBone(character, part.Name)
                    end
                    DamageController.DamageHumanoid(humanoid, severity)
                end
            end)
        end
    end
end

function DamageController.BindVehicle(vehicle)
    local chassis = vehicle and vehicle.PrimaryPart
    if not chassis then return end

    local function onVehicleTouched(otherPart)
        if not otherPart or not otherPart.Parent then return end
        local otherVehicle = otherPart:FindFirstAncestorOfClass("Model")
        if otherVehicle == vehicle then return end

        local now = os.clock()
        if not otherVehicle or not otherVehicle:GetAttribute("VehicleName") then
            local hitCharacter = otherPart:FindFirstAncestorOfClass("Model")
            local hitPlayer = hitCharacter and Players:GetPlayerFromCharacter(hitCharacter)
            local ownDriverId = vehicle:GetAttribute("DriverUserId")
            local hitDriverId = hitPlayer and hitPlayer.UserId
                or (hitCharacter and hitCharacter:GetAttribute("DriverUserId"))
            if ownDriverId and hitDriverId == ownDriverId then return end
            if now - (lastWorldHitAt[vehicle] or 0) < 0.65 then return end
            if not chassis.Parent or not otherPart:IsDescendantOf(workspace) then return end
            local relativeSpeed = (chassis.AssemblyLinearVelocity - otherPart.AssemblyLinearVelocity).Magnitude
            if relativeSpeed < ImpactThreshold then return end
            local effectiveMass = effectiveCollisionMass(chassis, otherPart)
            local impactEnergy = 0.5 * effectiveMass * relativeSpeed * relativeSpeed
            local resistance = math.max(vehicle:GetAttribute("VehicleImpactResistance") or 1, 0.25)
            local damage = math.clamp((relativeSpeed - ImpactThreshold) * 0.35
                + impactEnergy / 2200, 3, 65) / resistance
            lastWorldHitAt[vehicle] = now
            DamageController.DamageVehicle(vehicle, damage)
            return
        end

        local now = os.clock()
        if now - (lastVehicleHitAt[vehicle] or 0) < 0.6 then return end
        local otherChassis = otherVehicle.PrimaryPart
        if not otherChassis or not chassis.Parent or not otherChassis.Parent then return end

        local relativeSpeed = (chassis.AssemblyLinearVelocity - otherChassis.AssemblyLinearVelocity).Magnitude
        if relativeSpeed < ImpactThreshold then return end

        local separation = otherChassis.Position - chassis.Position
        if separation.Magnitude < 0.001 then return end
        local directionToOther = separation.Unit
        lastVehicleHitAt[vehicle] = now
        lastVehicleHitAt[otherVehicle] = now

        -- Native Roblox collision physics supplies the actual impulse/knockback.
        -- Durability damage additionally accounts for both assemblies' effective mass.
        local effectiveMass = effectiveCollisionMass(chassis, otherChassis)
        local impactEnergy = 0.5 * effectiveMass * relativeSpeed * relativeSpeed
        local damage = math.clamp((relativeSpeed - ImpactThreshold) * 0.35
            + impactEnergy / 2200, 4, 70)
        local resistanceA = math.max(vehicle:GetAttribute("VehicleImpactResistance") or 1, 0.25)
        local resistanceB = math.max(otherVehicle:GetAttribute("VehicleImpactResistance") or 1, 0.25)
        local damageToVehicle = damage / resistanceA
        local damageToOther = damage / resistanceB
        local guardUntil = vehicle:GetAttribute("WheelieGuardUntil") or 0
        if now < guardUntil and chassis.CFrame.LookVector:Dot(directionToOther) > 0.35 then
            damageToVehicle *= 0.15
            damageToOther *= 1.15
        end

        local otherGuardUntil = otherVehicle:GetAttribute("WheelieGuardUntil") or 0
        if now < otherGuardUntil and otherChassis.CFrame.LookVector:Dot(-directionToOther) > 0.35 then
            damageToOther *= 0.15
            damageToVehicle *= 1.15
        end

        local function applyCartSideProtection(targetVehicle, targetChassis, incomingDirection, incomingDamage)
            if targetVehicle:GetAttribute("VehicleName") ~= "Shopping Cart" then
                return incomingDamage
            end
            local driftUntil = targetVehicle:GetAttribute("DriftUntil") or 0
            local sideImpact = math.abs(targetChassis.CFrame.RightVector:Dot(incomingDirection)) > 0.6
            if now < driftUntil and sideImpact then return incomingDamage * 0.5 end
            return incomingDamage
        end

        damageToVehicle = applyCartSideProtection(vehicle, chassis, directionToOther, damageToVehicle)
        damageToOther = applyCartSideProtection(otherVehicle, otherChassis, -directionToOther, damageToOther)

        if vehicle:GetAttribute("VehicleName") == "Lawnmower" and chassis.CFrame.LookVector:Dot(directionToOther) > 0.6 then
            damageToOther *= 1.5
        end
        if otherVehicle:GetAttribute("VehicleName") == "Lawnmower" and otherChassis.CFrame.LookVector:Dot(-directionToOther) > 0.6 then
            damageToVehicle *= 1.5
        end

        local function cartDriftSideBonus(sourceVehicle, sourceChassis, towardTarget, targetDamage)
            if sourceVehicle:GetAttribute("VehicleName") ~= "Shopping Cart" then return targetDamage end
            local driftUntil = sourceVehicle:GetAttribute("DriftUntil") or 0
            local sideImpact = math.abs(sourceChassis.CFrame.RightVector:Dot(towardTarget)) > 0.6
            if now < driftUntil and sideImpact then return targetDamage * 1.6 end
            return targetDamage
        end
        damageToOther = cartDriftSideBonus(vehicle, chassis, directionToOther, damageToOther)
        damageToVehicle = cartDriftSideBonus(otherVehicle, otherChassis, -directionToOther, damageToVehicle)

        DamageController.DamageVehicle(vehicle, damageToVehicle)
        DamageController.DamageVehicle(otherVehicle, damageToOther)
    end

    -- The tire is usually the first contact point; listen on all collidable
    -- chassis/wheel parts instead of only the central chassis.
    for _, part in ipairs(vehicle:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            part.Touched:Connect(onVehicleTouched)
        end
    end
end

return DamageController

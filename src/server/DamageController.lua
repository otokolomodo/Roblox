-- Server-authoritative damage. Driver HP and vehicle durability are independent pools.
local Players = game:GetService("Players")
local VehicleFactory = require(script.Parent.VehicleFactory)
local RagdollController = require(script.Parent.RagdollController)

local DamageController = {}
local ImpactThreshold = 28
local lastHitAt = setmetatable({}, {__mode = "k"})
local lastVehicleHitAt = setmetatable({}, {__mode = "k"})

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
    local driverId = vehicle:GetAttribute("DriverUserId")
    local driver = type(driverId) == "number" and Players:GetPlayerByUserId(driverId)
    if driver then driver:SetAttribute("VehicleDurability", remaining) end
    if remaining <= 0 then
        if driver then driver:SetAttribute("VehicleDestroyed", true) end
        local seat = vehicle:FindFirstChild("DriverSeat")
        local occupant = seat and seat.Occupant
        if occupant then occupant.Sit = false end
        local character = driver and driver.Character or (occupant and occupant.Parent)
        if character then RagdollController.Recover(character) end
        VehicleFactory.destroy(vehicle)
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
                local hitFloor = otherPart == arenaFloor

                if (hitFloor or isVehicle) and speed >= ImpactThreshold then
                    lastHitAt[humanoid] = now
                    local severity = math.clamp((speed - ImpactThreshold) * 0.65, 5, 45)
                    if part.Name == "Head" then
                        severity *= 1.6
                    end
                    DamageController.DamageHumanoid(humanoid, severity)
                end
            end)
        end
    end
end

function DamageController.BindVehicle(vehicle)
    local chassis = vehicle and vehicle.PrimaryPart
    if not chassis then
        return
    end

    chassis.Touched:Connect(function(otherPart)
        local otherVehicle = otherPart and otherPart:FindFirstAncestorOfClass("Model")
        if not otherVehicle or otherVehicle == vehicle or not otherVehicle:GetAttribute("VehicleName") then
            return
        end

        local now = os.clock()
        if now - (lastVehicleHitAt[vehicle] or 0) < 0.6 then
            return
        end

        local otherChassis = otherVehicle.PrimaryPart
        if not otherChassis then
            return
        end

        local relativeSpeed = (chassis.AssemblyLinearVelocity - otherChassis.AssemblyLinearVelocity).Magnitude
        if relativeSpeed < ImpactThreshold then
            return
        end

        lastVehicleHitAt[vehicle] = now
        lastVehicleHitAt[otherVehicle] = now
        local damage = math.clamp((relativeSpeed - ImpactThreshold) * 0.9, 4, 55)
        local directionToOther = (otherChassis.Position - chassis.Position).Unit

        local damageToVehicle = damage
        local damageToOther = damage
        local guardUntil = vehicle:GetAttribute("WheelieGuardUntil") or 0
        if os.clock() < guardUntil and chassis.CFrame.LookVector:Dot(directionToOther) > 0.35 then
            damageToVehicle *= 0.15
            damageToOther *= 1.15
        end

        local otherGuardUntil = otherVehicle:GetAttribute("WheelieGuardUntil") or 0
        if os.clock() < otherGuardUntil and otherChassis.CFrame.LookVector:Dot(-directionToOther) > 0.35 then
            damageToOther *= 0.15
            damageToVehicle *= 1.15
        end

        local function applyCartSideProtection(targetVehicle, targetChassis, incomingDirection, incomingDamage)
            if targetVehicle:GetAttribute("VehicleName") ~= "Shopping Cart" then
                return incomingDamage
            end
            local driftUntil = targetVehicle:GetAttribute("DriftUntil") or 0
            local sideImpact = math.abs(targetChassis.CFrame.RightVector:Dot(incomingDirection)) > 0.6
            if os.clock() < driftUntil and sideImpact then
                return incomingDamage * 0.5
            end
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
            if os.clock() < driftUntil and sideImpact then
                return targetDamage * 1.6
            end
            return targetDamage
        end
        damageToOther = cartDriftSideBonus(vehicle, chassis, directionToOther, damageToOther)
        damageToVehicle = cartDriftSideBonus(otherVehicle, otherChassis, -directionToOther, damageToVehicle)

        DamageController.DamageVehicle(vehicle, damageToVehicle)
        DamageController.DamageVehicle(otherVehicle, damageToOther)
    end)
end

return DamageController

-- Physical melee props and symmetric vehicle-to-vehicle lasso tether.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DamageController = require(script.Parent.DamageController)

local CombatController = {}
local lastWeaponHitAt = setmetatable({}, {__mode = "k"})
local lassoCooldownUntil = {}

local WeaponNames = {
    DualSwords = true,
    DualAxes = true,
    Staff = true,
    Lasso = true,
}

local function getHand(character, right)
    local names = right and {"RightHand", "Right Arm"} or {"LeftHand", "Left Arm"}
    for _, name in ipairs(names) do
        local part = character:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            return part
        end
    end
    return nil
end

local function weldWeapon(hand, name, size, offset, color, material)
    local weapon = Instance.new("Part")
    weapon.Name = name
    weapon.Size = size
    weapon.Color = color
    weapon.Material = material or Enum.Material.Metal
    weapon.Anchored = false
    weapon.CanCollide = false
    weapon.CanTouch = true
    weapon.Massless = true
    weapon.CFrame = hand.CFrame * CFrame.new(offset)
    weapon.Parent = hand.Parent

    local weld = Instance.new("WeldConstraint")
    weld.Part0 = hand
    weld.Part1 = weapon
    weld.Parent = weapon
    return weapon
end

local function bindWeaponHit(weapon, ownerPlayer, ownerCharacter)
    weapon.Touched:Connect(function(otherPart)
        if not otherPart or not otherPart.Parent then return end
        local target = otherPart:FindFirstAncestorOfClass("Model")
        if not target or target == ownerCharacter then return end

        local ownerHumanoid = ownerCharacter:FindFirstChildOfClass("Humanoid")
        if not ownerHumanoid or ownerHumanoid.Health <= 0
            or ownerPlayer:GetAttribute("InLobby") == true
            or ownerPlayer:GetAttribute("VehicleDestroyed") == true
            or (ownerPlayer:GetAttribute("DriverHP") or 100) <= 0 then
            return
        end

        local targetVehicle = target:GetAttribute("VehicleName") ~= nil
        local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
        if targetVehicle then
            -- Never let a driver's own weapon damage their mounted vehicle.
            if target:GetAttribute("DriverUserId") == ownerPlayer.UserId then return end
        elseif not targetHumanoid or targetHumanoid.Health <= 0 then
            return
        end

        local hitKey = targetVehicle and target or targetHumanoid
        local now = os.clock()
        if now - (lastWeaponHitAt[hitKey] or 0) < 0.65 then
            return
        end

        local speed = (weapon.AssemblyLinearVelocity - otherPart.AssemblyLinearVelocity).Magnitude
        if speed < 12 then
            return
        end

        lastWeaponHitAt[hitKey] = now
        local damage = math.clamp((speed - 10) * 0.75, 6, 32)
        if targetVehicle then
            DamageController.DamageVehicle(target, damage)
        else
            DamageController.DamageHumanoid(targetHumanoid, damage)
        end
    end)
end

function CombatController.IsValidWeapon(name)
    return WeaponNames[name] == true
end

function CombatController.Equip(player, character, weaponName)
    if not WeaponNames[weaponName] then
        weaponName = "DualSwords"
    end

    local right = getHand(character, true)
    local left = getHand(character, false)
    if not right or not left then
        return
    end

    local old = character:FindFirstChild("MadWheelWeapons")
    if old then
        old:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = "MadWheelWeapons"
    folder.Parent = character

    if weaponName == "DualSwords" then
        for _, hand in ipairs({right, left}) do
            local sword = weldWeapon(hand, "Sword", Vector3.new(0.22, 0.22, 4), Vector3.new(0, -1.5, -0.2), Color3.fromRGB(205, 215, 225))
            sword.Parent = folder
            bindWeaponHit(sword, player, character)
        end
    elseif weaponName == "DualAxes" then
        for _, hand in ipairs({right, left}) do
            local handle = weldWeapon(hand, "AxeHandle", Vector3.new(0.25, 0.25, 2.5), Vector3.new(0, -1, 0), Color3.fromRGB(105, 70, 42), Enum.Material.Wood)
            handle.Parent = folder
            local blade = weldWeapon(hand, "AxeBlade", Vector3.new(1.2, 0.2, 0.9), Vector3.new(0, -2, -0.1), Color3.fromRGB(180, 190, 200))
            blade.Parent = folder
            bindWeaponHit(blade, player, character)
        end
    elseif weaponName == "Staff" then
        local staff = weldWeapon(right, "TwoHandedStaff", Vector3.new(0.3, 0.3, 7), Vector3.new(0, -1.2, 0), Color3.fromRGB(125, 83, 48), Enum.Material.Wood)
        staff.Parent = folder
        local leftWeld = Instance.new("WeldConstraint")
        leftWeld.Part0 = left
        leftWeld.Part1 = staff
        leftWeld.Parent = staff
        bindWeaponHit(staff, player, character)
    end
    character:SetAttribute("WeaponLoadout", weaponName)
end

local function isActiveDriver(player, record)
    if not player or player.Parent == nil or player:GetAttribute("InLobby") == true then
        return false
    end
    if player:GetAttribute("VehicleDestroyed") == true or (player:GetAttribute("DriverHP") or 100) <= 0 then
        return false
    end
    local model = record and record.model
    local chassis = model and model.Parent and model.PrimaryPart
    if not chassis or model:GetAttribute("DriverUserId") ~= player.UserId then
        return false
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0
end

local function nearestOpponent(player, vehicles)
    local ownRecord = vehicles[player]
    if not isActiveDriver(player, ownRecord) then
        return nil
    end
    local ownChassis = ownRecord.model.PrimaryPart
    local nearest, nearestDistance
    for otherPlayer, record in pairs(vehicles) do
        if otherPlayer ~= player and isActiveDriver(otherPlayer, record) then
            local targetChassis = record.model.PrimaryPart
            local distance = (targetChassis.Position - ownChassis.Position).Magnitude
            if distance <= 65 and (not nearestDistance or distance < nearestDistance) then
                nearest = record.model
                nearestDistance = distance
            end
        end
    end
    return nearest
end

function CombatController.TryLasso(player, vehicles)
    local now = os.clock()
    if now < (lassoCooldownUntil[player] or 0) then
        return false
    end

    local ownRecord = vehicles[player]
    if not isActiveDriver(player, ownRecord) then
        return false
    end
    local target = nearestOpponent(player, vehicles)
    local ownModel = ownRecord.model
    local ownChassis = ownModel.PrimaryPart
    local targetChassis = target and target.PrimaryPart
    if not targetChassis then
        return false
    end

    lassoCooldownUntil[player] = now + 12
    local a0 = Instance.new("Attachment")
    a0.Name = "LassoAttachment"
    a0.Parent = ownChassis
    local a1 = Instance.new("Attachment")
    a1.Name = "LassoAttachment"
    a1.Parent = targetChassis

    local rope = Instance.new("RopeConstraint")
    rope.Name = "MadWheelLasso"
    rope.Attachment0 = a0
    rope.Attachment1 = a1
    local distance = (ownChassis.Position - targetChassis.Position).Magnitude
    rope.Length = math.max(12, math.min(65, distance * 0.8))
    rope.Visible = true
    rope.Thickness = 0.12
    rope.Parent = ownChassis

    -- Equal and opposite impulse; the lighter vehicle receives the larger
    -- velocity change while both vehicles receive the same momentum change.
    local direction = targetChassis.Position - ownChassis.Position
    if direction.Magnitude > 0.001 then
        local impulse = direction.Unit * math.min(ownChassis.AssemblyMass, targetChassis.AssemblyMass) * 5
        ownChassis:ApplyImpulse(impulse)
        targetChassis:ApplyImpulse(-impulse)
    end

    task.delay(8, function()
        if rope.Parent then rope:Destroy() end
        if a0.Parent then a0:Destroy() end
        if a1.Parent then a1:Destroy() end
    end)
    return true
end

function CombatController.BindLassoEvent(vehicles)
    local event = ReplicatedStorage:FindFirstChild("UseLasso")
    if not event then
        event = Instance.new("RemoteEvent")
        event.Name = "UseLasso"
        event.Parent = ReplicatedStorage
    end
    event.OnServerEvent:Connect(function(player)
        if player:GetAttribute("SelectedWeapon") ~= "Lasso" then return end
        CombatController.TryLasso(player, vehicles)
    end)
end

return CombatController

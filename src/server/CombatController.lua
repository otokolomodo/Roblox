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

local function bindWeaponHit(weapon, ownerCharacter)
    weapon.Touched:Connect(function(otherPart)
        local target = otherPart and otherPart:FindFirstAncestorOfClass("Model")
        local humanoid = target and target:FindFirstChildOfClass("Humanoid")
        if not humanoid or target == ownerCharacter or humanoid.Health <= 0 then
            return
        end

        local now = os.clock()
        if now - (lastWeaponHitAt[humanoid] or 0) < 0.65 then
            return
        end

        local speed = (weapon.AssemblyLinearVelocity - otherPart.AssemblyLinearVelocity).Magnitude
        if speed < 12 then
            return
        end

        lastWeaponHitAt[humanoid] = now
        local damage = math.clamp((speed - 10) * 0.75, 6, 32)
        DamageController.DamageHumanoid(humanoid, damage)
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
            bindWeaponHit(sword, character)
        end
    elseif weaponName == "DualAxes" then
        for _, hand in ipairs({right, left}) do
            local handle = weldWeapon(hand, "AxeHandle", Vector3.new(0.25, 0.25, 2.5), Vector3.new(0, -1, 0), Color3.fromRGB(105, 70, 42), Enum.Material.Wood)
            handle.Parent = folder
            local blade = weldWeapon(hand, "AxeBlade", Vector3.new(1.2, 0.2, 0.9), Vector3.new(0, -2, -0.1), Color3.fromRGB(180, 190, 200))
            blade.Parent = folder
            bindWeaponHit(blade, character)
        end
    elseif weaponName == "Staff" then
        local staff = weldWeapon(right, "TwoHandedStaff", Vector3.new(0.3, 0.3, 7), Vector3.new(0, -1.2, 0), Color3.fromRGB(125, 83, 48), Enum.Material.Wood)
        staff.Parent = folder
        local leftWeld = Instance.new("WeldConstraint")
        leftWeld.Part0 = left
        leftWeld.Part1 = staff
        leftWeld.Parent = staff
        bindWeaponHit(staff, character)
    end
    character:SetAttribute("WeaponLoadout", weaponName)
end

local function nearestOpponent(player, vehicles)
    local ownRecord = vehicles[player]
    local ownChassis = ownRecord and ownRecord.model and ownRecord.model.PrimaryPart
    if not ownChassis then
        return nil
    end

    local nearest, nearestDistance
    for otherPlayer, record in pairs(vehicles) do
        if otherPlayer ~= player and record.model and record.model.Parent and record.model.PrimaryPart then
            local distance = (record.model.PrimaryPart.Position - ownChassis.Position).Magnitude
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
    local target = nearestOpponent(player, vehicles)
    local ownModel = ownRecord and ownRecord.model
    local ownChassis = ownModel and ownModel.PrimaryPart
    local targetChassis = target and target.PrimaryPart
    if not ownChassis or not targetChassis then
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
    rope.Length = math.max(12, math.min(65, distance * 0.55))
    rope.Visible = true
    rope.Thickness = 0.12
    rope.Parent = ownChassis

    -- Equal and opposite impulse; masses and traction decide who moves farther.
    local direction = (targetChassis.Position - ownChassis.Position).Unit
    local impulse = direction * math.min(ownChassis.AssemblyMass, targetChassis.AssemblyMass) * 5
    ownChassis:ApplyImpulse(impulse)
    targetChassis:ApplyImpulse(-impulse)

    task.delay(8, function()
        if rope.Parent then
            rope:Destroy()
        end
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

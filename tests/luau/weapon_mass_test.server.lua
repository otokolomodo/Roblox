-- Roblox Engine regression for physical weapon mass and ragdoll hand grips.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")

local function expect(condition, message)
    if not condition then
        error("[WEAPON MASS TEST FAILED] " .. message, 2)
    end
end

local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke", 10)
expect(bridge ~= nil, "Production physics bridge is missing")
local description = Instance.new("HumanoidDescription")
local rig = Players:CreateHumanoidModelFromDescriptionAsync(
    description, Enum.HumanoidRigType.R15)
description:Destroy()
rig.Name = "MadWheelWeaponMassTestRig"
rig.Parent = Workspace
rig:PivotTo(CFrame.new(0, 8, 0))

local owner = {
    UserId = 0,
    GetAttribute = function()
        return nil
    end,
}

local function equip(name)
    expect(bridge:Invoke("equipWeapon", {character = rig, player = owner, weaponName = name}) == true,
        "Production weapon equip failed for " .. name)
    local folder = rig:FindFirstChild("MadWheelWeapons")
    expect(folder ~= nil, "Weapon folder missing for " .. name)
    local mass = 0
    local physicalParts = 0
    for _, item in ipairs(folder:GetDescendants()) do
        if item:IsA("BasePart") then
            physicalParts += 1
            expect(item.Massless == false, name .. " contains a massless weapon part")
            expect(item:GetMass() > 0, name .. " weapon part has no physical mass")
            mass += item:GetMass()
        end
    end
    expect(physicalParts > 0 and mass > 0, name .. " has no physical weapon mass")
    return mass, folder
end

local swordMass = equip("DualSwords")
local axeMass = equip("DualAxes")
local staffMass, staffFolder = equip("Staff")
expect(axeMass > swordMass, "DualAxes should have greater physical mass than DualSwords")
expect(staffMass > swordMass, "Staff should have greater physical mass than DualSwords")
expect(staffFolder:FindFirstChild("MW_StaffLeftGripJoint") ~= nil,
    "Staff second hand is not connected with its physical ball socket")

-- Re-equipping must not leave stale hand attachments behind.
equip("Staff")
local leftHand = rig:FindFirstChild("LeftHand")
local gripCount = 0
for _, item in ipairs(leftHand:GetChildren()) do
    if item.Name == "MW_StaffLeftHandGrip" then
        gripCount += 1
    end
end
expect(gripCount == 1, "Re-equipping Staff left duplicate hand grip attachments")

print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    swordMass, axeMass, staffMass))
rig:Destroy()
return {passed = true, swordMass = swordMass, axeMass = axeMass, staffMass = staffMass}

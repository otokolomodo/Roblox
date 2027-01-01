-- Roblox Engine regression for physical weapon mass and ragdoll hand grips.
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")

local function expect(condition, message)
    if not condition then
        error("[WEAPON MASS TEST FAILED] " .. message, 2)
    end
end

print("[WEAPON MASS TEST] start")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer", 10)
expect(serverFolder ~= nil, "Production server folder is missing")
local CombatController = require(serverFolder:WaitForChild("CombatController", 10))
expect(CombatController ~= nil, "Production CombatController did not load")
local testOwner = {
    UserId = 0,
    GetAttribute = function()
        return nil
    end,
}
-- Minimal real BasePart rig: avoids avatar-description network latency while
-- exercising the production Equip path and Roblox's actual mass solver.
local rig = Instance.new("Model")
rig.Name = "MadWheelWeaponMassTestRig"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Anchored = true
root.Position = Vector3.new(0, 8, 0)
root.Parent = rig
for _, handName in ipairs({"RightHand", "LeftHand"}) do
    local hand = Instance.new("Part")
    hand.Name = handName
    hand.Size = Vector3.new(1, 1, 1)
    hand.Anchored = true
    hand.Position = root.Position + Vector3.new(handName == "RightHand" and 1 or -1, 0, 0)
    hand.Parent = rig
end
rig.PrimaryPart = root
rig.Parent = Workspace

local function equip(name)
    print("[WEAPON MASS TEST] equip begin " .. name)
    CombatController.Equip(testOwner, rig, name)
    print("[WEAPON MASS TEST] equip returned " .. name)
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

local function runWeaponMassTest()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local resultChannel = ReplicatedStorage:FindFirstChild("MadWheelWeaponResult")
local function reportStage(stage)
    if resultChannel then resultChannel.Value = "RUNNING|" .. stage end
end
reportStage("enter weapon test")
local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer")
reportStage("require Raycer")
local sharedFolder = ReplicatedStorage:WaitForChild("MadWheelShared")
local raycerFolder = sharedFolder:FindFirstChild("Raycer")
assert(raycerFolder and raycerFolder:IsA("Folder"), "Raycer Folder mapping is missing")
local raycerInit = raycerFolder:FindFirstChild("initModule")
assert(raycerInit and raycerInit:IsA("ModuleScript"), "Raycer initModule ModuleScript is missing")
require(raycerInit)
reportStage("Raycer init loaded")

reportStage("require VehicleFactory")
require(serverFolder:WaitForChild("VehicleFactory"))
reportStage("VehicleFactory loaded")

reportStage("require DamageController")
require(serverFolder:WaitForChild("DamageController"))
reportStage("DamageController loaded")

reportStage("require CombatController")
local CombatController = require(serverFolder:WaitForChild("CombatController"))
reportStage("CombatController loaded")

local testOwner = {
    UserId = 0,
    GetAttribute = function() return nil end,
}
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
rig.Parent = workspace

local function equip(name)
    reportStage("equip " .. name)
    CombatController.Equip(testOwner, rig, name)
    reportStage("equipped " .. name)
    local folder = rig:FindFirstChild("MadWheelWeapons")
    assert(folder, "Weapon folder missing for " .. name)
    local mass, parts = 0, 0
    for _, item in ipairs(folder:GetDescendants()) do
        if item:IsA("BasePart") then
            parts += 1
            assert(item.Massless == false, name .. " has massless part")
            assert(item:GetMass() > 0, name .. " has zero mass")
            mass += item:GetMass()
        end
    end
    assert(parts > 0 and mass > 0, name .. " has no physical mass")
    return mass, folder
end

local ok, result = pcall(function()
    local swordMass = equip("DualSwords")
    local axeMass = equip("DualAxes")
    local staffMass, staffFolder = equip("Staff")
    assert(axeMass > swordMass, "DualAxes mass is not greater than DualSwords")
    assert(staffMass > swordMass, "Staff mass is not greater than DualSwords")
    assert(staffFolder:FindFirstChild("MW_StaffLeftGripJoint", true),
        "Staff second hand BallSocketConstraint is missing")
    reportStage("re-equip Staff")
    equip("Staff")
    local leftHand = rig:FindFirstChild("LeftHand")
    local gripCount = 0
    for _, item in ipairs(leftHand:GetChildren()) do
        if item.Name == "MW_StaffLeftHandGrip" then gripCount += 1 end
    end
    assert(gripCount == 1, "Staff re-equip left duplicate hand attachments")
    return {passed = true, swordMass = swordMass, axeMass = axeMass, staffMass = staffMass}
end)
rig:Destroy()
if not ok then error("[WEAPON MASS TEST FAILED] " .. tostring(result)) end
print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    result.swordMass, result.axeMass, result.staffMass))
return result
end
return runWeaponMassTest

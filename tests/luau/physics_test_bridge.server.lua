-- Unsandboxed server bridge. The BindableFunction instance itself is sandboxed
-- so Open Cloud's sandboxed task can invoke production modules safely.
local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer")
local RagdollController = require(serverFolder:WaitForChild("RagdollController"))
local AvatarRagdollFactory = require(serverFolder:WaitForChild("AvatarRagdollFactory"))
local ActiveRagdollController = require(serverFolder:WaitForChild("ActiveRagdollController"))
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke")

bridge.OnInvoke = function(action, payload, seed)
    if action == "createAvatar" then
        return AvatarRagdollFactory.Create(payload)
    elseif action == "ragdoll" then
        return RagdollController.EnableRagdoll(payload)
    elseif action == "collapse" then
        return RagdollController.ApplySpawnCollapse(payload, seed)
    elseif action == "activeStart" then
        return ActiveRagdollController.Start(payload)
    elseif action == "activeMove" then
        return ActiveRagdollController.SetMoveDirection(payload, seed)
    elseif action == "activeJump" then
        return ActiveRagdollController.Jump(payload)
    elseif action == "activeStop" then
        return ActiveRagdollController.Stop(payload, seed)
    elseif action == "weaponMass" then
        local CombatController = require(serverFolder:WaitForChild("CombatController"))
        local testOwner = {
            UserId = 0,
            GetAttribute = function()
                return nil
            end,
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
            CombatController.Equip(testOwner, rig, name)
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
            assert(staffFolder:FindFirstChild("MW_StaffLeftGripJoint"),
                "Staff second hand BallSocketConstraint is missing")
            equip("Staff")
            local leftHand = rig:FindFirstChild("LeftHand")
            local gripCount = 0
            for _, item in ipairs(leftHand:GetChildren()) do
                if item.Name == "MW_StaffLeftHandGrip" then
                    gripCount += 1
                end
            end
            assert(gripCount == 1, "Staff re-equip left duplicate hand attachments")
            return {passed = true, swordMass = swordMass, axeMass = axeMass, staffMass = staffMass}
        end)
        rig:Destroy()
        if not ok then
            error("[WEAPON MASS TEST FAILED] " .. tostring(result))
        end
        print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
            result.swordMass, result.axeMass, result.staffMass))
        return result
    end
    error("Unknown physics test bridge action: " .. tostring(action))
end
bridge:SetAttribute("MadWheelBridgeReady", true)
print("[PHYSICS TEST] Unsandboxed avatar-factory and ragdoll bridges ready.")

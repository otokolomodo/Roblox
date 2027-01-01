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
    elseif action == "equipWeapon" then
        local CombatController = require(serverFolder:WaitForChild("CombatController"))
        local testOwner = {
            UserId = 0,
            GetAttribute = function()
                return nil
            end,
        }
        CombatController.Equip(testOwner, payload.character, payload.weaponName)
        return payload.character:FindFirstChild("MadWheelWeapons") ~= nil
    end
    error("Unknown physics test bridge action: " .. tostring(action))
end
print("[PHYSICS TEST] Unsandboxed avatar-factory and ragdoll bridges ready.")

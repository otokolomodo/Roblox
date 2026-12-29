-- Unsandboxed server bridge. The BindableFunction instance itself is sandboxed
-- so Open Cloud's sandboxed task can invoke production modules safely.
local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer")
local RagdollController = require(serverFolder:WaitForChild("RagdollController"))
local AvatarRagdollFactory = require(serverFolder:WaitForChild("AvatarRagdollFactory"))
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke")

bridge.OnInvoke = function(action, payload, seed)
    if action == "createAvatar" then
        return AvatarRagdollFactory.Create(payload)
    elseif action == "ragdoll" then
        return RagdollController.EnableRagdoll(payload)
    elseif action == "collapse" then
        return RagdollController.ApplySpawnCollapse(payload, seed)
    end
    error("Unknown physics test bridge action: " .. tostring(action))
end
print("[PHYSICS TEST] Unsandboxed avatar-factory and ragdoll bridges ready.")

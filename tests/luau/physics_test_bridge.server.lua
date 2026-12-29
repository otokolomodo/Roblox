-- Unsandboxed server bridge. The BindableFunction instance itself is sandboxed
-- so Open Cloud's sandboxed task can invoke this callback safely.
local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer")
local RagdollController = require(serverFolder:WaitForChild("RagdollController"))
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke")

bridge.OnInvoke = function(character)
    return RagdollController.EnableRagdoll(character)
end
print("[PHYSICS TEST] Unsandboxed production-module bridge ready.")

-- Test-only bridge: the Open Cloud GameServer task runs in a sandboxed thread.
-- This server Script is unsandboxed and invokes the exact production module.
local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:WaitForChild("MadWheelServer")
local RagdollController = require(serverFolder:WaitForChild("RagdollController"))

local bridge = Instance.new("BindableFunction")
bridge.Name = "MadWheelPhysicsTestBridge"
bridge.OnInvoke = function(character)
    return RagdollController.EnableRagdoll(character)
end
bridge.Parent = ServerScriptService
print("[PHYSICS TEST] Unsandboxed production-module bridge ready.")

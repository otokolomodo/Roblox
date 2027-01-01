local ServerScriptService = game:GetService("ServerScriptService")
local resultChannel = ServerScriptService:WaitForChild("MadWheelGaitResult", 15)
assert(resultChannel, "Gait result channel is missing")
local deadline = os.clock() + 90
local result = resultChannel.Value
while result == "WAITING" or result == "RUNNING" do
    assert(os.clock() < deadline, "Timed out waiting for Roblox Engine gait result")
    task.wait(0.25)
    result = resultChannel.Value
end
assert(string.sub(result, 1, 5) == "PASS|", "Gait engine test failed: " .. tostring(result))
print("[GAIT PELVIS TEST PASS] " .. tostring(result))

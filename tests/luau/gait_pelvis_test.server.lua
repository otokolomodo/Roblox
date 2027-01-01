local ReplicatedStorage = game:GetService("ReplicatedStorage")
local resultChannel = ReplicatedStorage:WaitForChild("MadWheelGaitResult")
local deadline = os.time() + 90
local result = resultChannel.Value
while result == "WAITING" or result == "RUNNING" do
    assert(os.time() < deadline, "Timed out waiting for Roblox Engine gait result")
    task.wait(0.25)
    result = resultChannel.Value
end
assert(string.sub(result, 1, 5) == "PASS|", "Gait engine test failed: " .. tostring(result))
print("[GAIT PELVIS TEST PASS] " .. tostring(result))

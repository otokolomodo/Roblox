local ServerScriptService = game:GetService("ServerScriptService")
local resultChannel = ServerScriptService:WaitForChild("MadWheelWeaponResult", 15)
assert(resultChannel, "Weapon result channel is missing")
local deadline = os.clock() + 90
local result = resultChannel.Value
while result == "WAITING" or result == "RUNNING" do
    assert(os.clock() < deadline, "Timed out waiting for Roblox Engine weapon result")
    task.wait(0.25)
    result = resultChannel.Value
end
assert(string.sub(result, 1, 5) == "PASS|", "Weapon mass engine test failed: " .. tostring(result))
print("[WEAPON MASS TEST PASS] " .. tostring(result))

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local resultChannel = ReplicatedStorage:WaitForChild("MadWheelWeaponResult")
local deadline = os.time() + 90
local result = resultChannel.Value
while result == "WAITING" or result == "RUNNING" do
    assert(os.time() < deadline, "Timed out waiting for Roblox Engine weapon result")
    task.wait(0.25)
    result = resultChannel.Value
end
assert(string.sub(result, 1, 5) == "PASS|", "Weapon mass engine test failed: " .. tostring(result))
print("[WEAPON MASS TEST PASS] " .. tostring(result))

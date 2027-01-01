local ServerScriptService = game:GetService("ServerScriptService")
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke", 10)
assert(bridge, "Production physics test runner is missing")
local request = "weapon:" .. tostring(os.clock())
bridge:SetAttribute("MadWheelTestResult", request .. "|QUEUED")
bridge:SetAttribute("MadWheelTestRequest", request)
local deadline = os.clock() + 100
local result = bridge:GetAttribute("MadWheelTestResult")
while (not result or string.sub(result, 1, #request + 1) ~= request .. "|"
    or string.find(result, "|RUNNING", 1, true) or string.find(result, "|QUEUED", 1, true))
    and os.clock() < deadline do
    task.wait(0.25)
    result = bridge:GetAttribute("MadWheelTestResult")
end
assert(result and string.sub(result, 1, #request + 5) == request .. "|PASS",
    "Weapon mass engine test did not pass: " .. tostring(result))
print("[WEAPON MASS TEST PASS] Server-side physical weapon regression completed.")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local resultChannel = ReplicatedStorage:FindFirstChild("MadWheelGaitResult")
assert(resultChannel and resultChannel:IsA("StringValue"), "Gait result channel is missing")
for attempt = 1, 180 do
    local result = resultChannel.Value
    if string.sub(result, 1, 5) == "PASS|" then
        print("[GAIT PELVIS TEST PASS] " .. result)
        return true
    elseif string.sub(result, 1, 5) == "FAIL|" then
        error("Gait engine test failed: " .. result)
    end
    if attempt % 20 == 0 then
        print("[GAIT PELVIS TEST WAIT] " .. result)
    end
    task.wait(0.5)
end
error("Timed out waiting for server-side gait/pelvis regression result")

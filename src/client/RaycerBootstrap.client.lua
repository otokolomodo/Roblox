-- Start Raycer once per client. The framework discovers tagged cars automatically.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Raycer = require(ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("Raycer"))
Raycer.initClient()

-- Start Raycer once per client. The framework discovers tagged cars automatically.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local raycerModule = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("Raycer")
local Raycer = require(raycerModule)
Raycer.initClient()

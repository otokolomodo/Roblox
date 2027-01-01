-- Start Raycer once per client. The framework discovers tagged cars automatically.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local raycerFolder = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("Raycer")
local Raycer = require(raycerFolder:WaitForChild("initModule"))
Raycer.initClient()

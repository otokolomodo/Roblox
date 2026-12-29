-- Touch-first vehicle controls with keyboard fallback.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("DriveVehicle")
local gui = Instance.new("ScreenGui")
gui.Name = "MadWheelVehicleControls"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 15
gui.Parent = player:WaitForChild("PlayerGui")

local held = {gas = false, reverse = false, brake = false, left = false, right = false}
local buttons = {}
local function makeButton(name, text, size, position)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = size
    b.Position = position
    b.AnchorPoint = Vector2.new(1, 1)
    b.BackgroundColor3 = Color3.fromRGB(30, 38, 52)
    b.BackgroundTransparency = 0.18
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextScaled = true
    b.Font = Enum.Font.GothamBlack
    b.Visible = false
    b.Parent = gui
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then held[name] = true end
    end)
    b.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then held[name] = false end
    end)
    buttons[name] = b
end

makeButton("left", "◀", UDim2.fromOffset(64, 64), UDim2.new(0, 84, 1, -24))
makeButton("right", "▶", UDim2.fromOffset(64, 64), UDim2.new(0, 154, 1, -24))
makeButton("reverse", "REV", UDim2.fromOffset(52, 52), UDim2.new(1, -152, 1, -24))
makeButton("brake", "■", UDim2.fromOffset(64, 64), UDim2.new(1, -88, 1, -24))
makeButton("gas", "▲", UDim2.fromOffset(72, 72), UDim2.new(1, -18, 1, -96))

local keys = {
    [Enum.KeyCode.W] = "gas", [Enum.KeyCode.Up] = "gas",
    [Enum.KeyCode.S] = "reverse", [Enum.KeyCode.Down] = "reverse",
    [Enum.KeyCode.Space] = "brake",
    [Enum.KeyCode.A] = "left", [Enum.KeyCode.Left] = "left",
    [Enum.KeyCode.D] = "right", [Enum.KeyCode.Right] = "right",
}
UserInputService.InputBegan:Connect(function(input, processed)
    if not processed and keys[input.KeyCode] then held[keys[input.KeyCode]] = true end
end)
UserInputService.InputEnded:Connect(function(input)
    if keys[input.KeyCode] then held[keys[input.KeyCode]] = false end
end)

local accumulator = 0
RunService.RenderStepped:Connect(function(dt)
    local active = player:GetAttribute("InLobby") ~= true and player:GetAttribute("VehicleDestroyed") ~= true and (player:GetAttribute("DriverHP") or 100) > 0
    for _, b in pairs(buttons) do b.Visible = active end
    if not active then
        for key in pairs(held) do held[key] = false end
        if accumulator > 0 then remote:FireServer(0, 0, 0); accumulator = 0 end
        return
    end
    accumulator += dt
    if accumulator < 0.08 then return end
    accumulator = 0
    local throttle = held.gas and 1 or (held.reverse and -1 or 0)
    local steer = (held.left and 1 or 0) - (held.right and 1 or 0)
    local brake = held.brake and 1 or 0
    remote:FireServer(throttle, steer, brake)
end)

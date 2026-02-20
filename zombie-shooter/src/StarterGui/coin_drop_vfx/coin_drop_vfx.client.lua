-- coin_drop_vfx.client.lua
-- Shows floating "+X Scraps" text when the local player earns coins
-- Place inside StarterGui > coin_drop_vfx (ScreenGui)
local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local coin_drop_remote = replicatclient.game_remotez:WaitForChild("coin_drop")

local function create_floating_text(amount: number, world_position: Vector3)
	local part = Instance.new("Part")
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.Position = world_position + Vector3.new(0, 3, 0)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = workspace

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(4, 0, 1.5, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = "+" .. tostring(amount) .. " Scraps"
	label.TextColor3 = Color3.fromRGB(255, 215, 0)
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	local move_tween = TweenService:Create(part,
		TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = part.Position + Vector3.new(0, 5, 0) }
	)
	local fade_tween = TweenService:Create(label,
		TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)

	move_tween:Play()
	fade_tween:Play()

	fade_tween.Completed:Connect(function()
		part:Destroy()
	end)
end

coin_drop_remote.OnClientEvent:Connect(function(amount: number, position: Vector3)
	create_floating_text(amount, position)
end)

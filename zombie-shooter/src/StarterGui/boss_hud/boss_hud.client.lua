-- boss_hud.client.lua
-- Displays boss health bar when a boss wave spawns
-- Place inside StarterGui > boss_hud (ScreenGui, ResetOnSpawn = false)
local replicatclient = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local playerSV = game:GetService("Players")

local game_remotez = replicatclient:WaitForChild("game_remotez")
local boss_spawned       = game_remotez:WaitForChild("boss_spawned")
local boss_health_update = game_remotez:WaitForChild("boss_health_update")
local boss_died          = game_remotez:WaitForChild("boss_died")

-- Build the UI
local player_gui = playerSV.LocalPlayer:WaitForChild("PlayerGui")

local screen_gui = Instance.new("ScreenGui")
screen_gui.Name = "BossHealthBar"
screen_gui.ResetOnSpawn = false
screen_gui.Parent = player_gui

local container = Instance.new("Frame")
container.Name = "BossContainer"
container.Size = UDim2.new(0.5, 0, 0.055, 0)
container.Position = UDim2.new(0.25, 0, 0.05, 0)
container.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
container.BorderSizePixel = 0
container.Visible = false
container.Parent = screen_gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = container

local fill = Instance.new("Frame")
fill.Name = "HealthFill"
fill.Size = UDim2.new(1, 0, 1, 0)
fill.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
fill.BorderSizePixel = 0
fill.Parent = container

local fill_corner = Instance.new("UICorner")
fill_corner.CornerRadius = UDim.new(0, 8)
fill_corner.Parent = fill

local boss_name_label = Instance.new("TextLabel")
boss_name_label.Name = "BossName"
boss_name_label.Size = UDim2.new(1, 0, 1, 0)
boss_name_label.BackgroundTransparency = 1
boss_name_label.Text = "BOSS"
boss_name_label.TextColor3 = Color3.fromRGB(255, 255, 255)
boss_name_label.TextStrokeTransparency = 0.3
boss_name_label.Font = Enum.Font.GothamBold
boss_name_label.TextScaled = true
boss_name_label.ZIndex = 2
boss_name_label.Parent = container

-- Events
boss_spawned.OnClientEvent:Connect(function(boss_model_name: string, wave: number)
	boss_name_label.Text = string.upper(boss_model_name) .. "  —  WAVE " .. wave
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
	container.Visible = true
end)

boss_health_update.OnClientEvent:Connect(function(current_hp: number, max_hp: number)
	local ratio = math.clamp(current_hp / max_hp, 0, 1)
	TweenService:Create(fill, TweenInfo.new(0.3), {
		Size = UDim2.new(ratio, 0, 1, 0),
	}):Play()

	if ratio > 0.5 then
		fill.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
	elseif ratio > 0.25 then
		fill.BackgroundColor3 = Color3.fromRGB(200, 100, 30)
	else
		fill.BackgroundColor3 = Color3.fromRGB(200, 30, 60)
	end
end)

boss_died.OnClientEvent:Connect(function()
	boss_name_label.Text = "BOSS DEFEATED!"
	task.wait(3)
	TweenService:Create(container, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	task.wait(0.5)
	container.Visible = false
	container.BackgroundTransparency = 0
end)

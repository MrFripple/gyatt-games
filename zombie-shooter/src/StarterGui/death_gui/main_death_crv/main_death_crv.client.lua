local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local replicatserver = game:GetService("ServerScriptService")
local srv_storag = game:GetService("ServerStorage")
local tweenSV = game:GetService("TweenService")
local CutsceneService = require(replicatclient.CutsceneService)

local gui = script.Parent
local background = script.Parent.background
local snd = script.Parent.game_over

local depth = game.Lighting.DepthOfField
local cam = workspace.CurrentCamera
local lobby = replicatclient.game_remotez.lobby_remote
local BIND_player = replicatclient.game_remotez.player_on_death
local BIND_camera = replicatclient.game_remotez.BIND_cam_reset
local game_over = replicatclient.game_remotez.play_game_over
local player_crv = playerSV.LocalPlayer
local char = player_crv.Character

local TINFO = TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
local fade = tweenSV:Create(background, TINFO, {BackgroundTransparency = 0})

char.Humanoid.Died:Connect(function()
	BIND_player:FireServer()
end)

player_crv.CharacterAdded:Connect(function()
	cam.CameraType = Enum.CameraType.Custom
end)

game_over.OnClientEvent:Connect(function()
	repeat task.wait()
		cam.CameraType = Enum.CameraType.Scriptable
	until cam.CameraType == Enum.CameraType.Scriptable
	cam.CFrame = workspace.cam_pos.CFrame
	snd:Play()
	gui.Enabled = true
	depth.Enabled = true
	--cutscene:Play()
	task.wait(14)
	fade:Play()
	task.wait(4)
	BIND_camera:Fire()
	lobby:FireServer()
end)


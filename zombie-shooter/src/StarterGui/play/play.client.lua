local replicatclient = game:GetService("ReplicatedStorage")
local camera = workspace.CurrentCamera
local playerSV = game:GetService("Players")
local remote_rwq = replicatclient.game_remotez.call_kill

local snd = script.Sound
remote_rwq.OnClientEvent:Connect(function()
	snd:Play()
end)


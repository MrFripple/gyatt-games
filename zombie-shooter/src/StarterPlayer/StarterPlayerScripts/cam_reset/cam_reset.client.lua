local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local light = game.Lighting.DepthOfField
local remote = replicatclient.game_remotez.BIND_cam_reset
local camera = workspace.CurrentCamera
local plyr_crv = playerSV.LocalPlayer


remote.Event:Connect(function()
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = plyr_crv.Character.Humanoid
	light.Enabled = false
end)
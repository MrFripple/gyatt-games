local replicatclient = game:GetService("ReplicatedStorage")
local playerSV = game:GetService("Players")
local remote_rwq = replicatclient.game_remotez.call_kill

return function(OnHitEventData, TaggerCharacter, TargetHumanoid, Damage, IsHeadshot, IsCritical, Tool)
	--have fun
	TargetHumanoid.Died:Connect(function()
		remote_rwq:FireClient(playerSV:GetPlayerFromCharacter(TaggerCharacter))
	end)
end
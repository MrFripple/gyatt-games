local work_sc = game:GetService("Workspace")
local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local replicatserver = game:GetService("ServerScriptService")
local srv_storag = game:GetService("ServerStorage")

local in_game = replicatclient.in_rnd
local in_game2 = replicatclient.in_game_rnd

local BIND_player = replicatclient.game_remotez.player_on_death
local game_over = replicatclient.game_remotez.play_game_over
local npc_fol = workspace.npc_fol
local intermission_pak = replicatserver.intermission:GetChildren()

local on_round = {}

playerSV.PlayerAdded:Connect(function(plyr)
	plyr.CharacterAdded:Connect(function(char)
		if in_game.Value == true then
			table.insert(on_round, plyr.Name)
		else
			
		end
	end)
	
	
end)

in_game2.Changed:Connect(function()
	for ind, plyr in pairs(playerSV:GetPlayers()) do
		local char = plyr.Character
		if in_game2.Value == false and in_game.Value == true and char.Humanoid.Health == 0 then
			plyr:LoadCharacter()
		end
	end
end)

replicatclient.in_rnd.Changed:Connect(function(bool)
	if bool and #on_round > 1 then
		for ind, plyr in ipairs(playerSV:GetPlayers()) do
			local char = plyr.Character
			local humanoid = char.Humanoid
			local duplicate_tab = table.find(on_round, plyr.Name)
			
			if table.find(on_round, plyr.Name) then
				print("duplicated")
			else
				table.insert(on_round, plyr.Name)
			end

		end
	end
end)


BIND_player.OnServerEvent:Connect(function(plyr_crv)
	if table.find(on_round, plyr_crv.Name) then
		table.remove(on_round, table.find(on_round, plyr_crv.Name))
	end
	
	if #on_round == 0 then
		in_game.Value = false
		in_game2.Value = false
		task.wait(0.5)
		game_over:FireAllClients()
	end
	npc_fol:ClearAllChildren()
	
end)

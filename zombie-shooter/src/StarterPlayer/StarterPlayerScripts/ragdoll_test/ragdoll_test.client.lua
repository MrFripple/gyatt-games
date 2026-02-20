local collectSV = game:GetService("CollectionService")
local debrisSV = game:GetService("Debris")
local replicatclient = game:GetService("ReplicatedStorage")
local replicatserver = game:GetService("ServerScriptService")
local ragdoll_modu = require(replicatclient.game_modular.Ragdoll)
--local ragdoll_req = replicatclient.game_remotez.ragdoll
local ingame_rnd = replicatclient.in_game_rnd

local inpulse = Vector3.new(0,600, 0)

--ragdoll_req.OnClientEvent:Connect(function(char) --function for single char only
--	local char_rag = char:Clone()
--	ragdoll_req:FireServer()
--	char_rag.Parent = workspace
--	ragdoll_modu.Ragdoll(char_rag)
--	ragdoll_modu.SetMotorsEnabled(char_rag, false)
--	char_rag.HumanoidRootPart.AlignOrientation:Destroy()

--	debrisSV:AddItem(char_rag, 4)
--end)

workspace.npc_fol.ChildAdded:Connect(function(child)
	child:WaitForChild("Humanoid").Died:Connect(function()
		local char_rag = replicatclient.ragdoll[child.Name]:Clone()
		if char_rag.Name == "Cloaker" then
			char_rag.Head.death:Play()
		end
		char_rag.Parent = workspace
		char_rag:PivotTo(child.HumanoidRootPart.death_pos.Value)
		ragdoll_modu.Ragdoll(char_rag)
		ragdoll_modu.SetMotorsEnabled(char_rag, false)
		char_rag.HumanoidRootPart.AlignOrientation:Destroy()

		debrisSV:AddItem(char_rag, 4)
	end)
end)

ingame_rnd.Changed:Connect(function(bool) --checks if there are still empty models (most were cloned without models)
	if bool == false then
		task.wait(2)
		for ind, empty in pairs(workspace:GetChildren()) do
			if empty.Name == "Infantry" then
				empty:Destroy()
			end
		end
	end
end)
	

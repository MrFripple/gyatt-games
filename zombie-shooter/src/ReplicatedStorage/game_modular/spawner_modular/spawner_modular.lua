local collectSV = game:GetService("CollectionService")
local srv_storag = game:GetService("ServerStorage")
local replicatclient = game:GetService("ReplicatedStorage")
local smodule = {}


function smodule.spawn_npc(name, requested_num)
	local existing_teleport = srv_storag.ssrc_security_dir:FindFirstChild(name)
	local portal_part = workspace.spawn_point:GetChildren()
	
	if existing_teleport then
		for ind = 1, requested_num do
			local newTELE = existing_teleport:Clone()
			local dir_pick = portal_part[math.random(1, #portal_part)]
			
			newTELE.Parent = workspace.npc_fol
			newTELE:PivotTo(dir_pick.CFrame)
			
			srv_storag.Remaining.Value = #workspace.npc_fol:GetChildren()

		end
	else
		warn("Entity requested are dismatched, Requesting a name with Matched case")
	end
end


return smodule

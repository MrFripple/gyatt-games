--no longer used, Too complicated to implement

local CollectSV = game:GetService("CollectionService")
local runSV = game:GetService("RunService")
local replicatclient = game:GetService("ReplicatedStorage")
local playerSV = game:GetService("Players")
local replicatserver = game:GetService("ServerStorage")
local directory_walker = require(replicatserver.SimplePath)
local ragdoll_modular = require(replicatclient.game_modular.Ragdoll)
local ingame = replicatclient.in_game_rnd
local ragdoll_req = replicatclient.game_remotez.ragdoll
local remain_BIND = replicatclient.game_remotez.BIND_remaining_val
local remote = replicatclient.game_remotez.ragdoll

local infantry = {}
local game_evt

function destroy_find_client(npc_BUND)
	local existing_npc_dir = table.find(infantry, npc_BUND)
	table.remove(infantry, existing_npc_dir)
	ragdoll_req:FireAllClients(npc_BUND.bundle_var)
	
	npc_BUND.bundle_var.pmmd:Destroy()
	ragdoll_req.OnServerEvent:Wait()
	npc_BUND.bundle_var:Destroy()
end

function findTarget(bundle) --specifies humanoidroot part
	local players = game.Players:GetPlayers()
	local maxDistance = 5000
	local nearestTarget

	for index, player in pairs(players) do
		if player.Character then
			local tar = player.Character
			local distance = (bundle.HumanoidRootPart.Position - tar.HumanoidRootPart.Position).Magnitude

			if distance < maxDistance then
				nearestTarget = tar
				maxDistance = distance
			end
		end
	end

	return nearestTarget
end

function create_path_for_npc()
	for ind, infantry in pairs(infantry) do
		local npc_dir = directory_walker.new(infantry.bundle_var)
		infantry.npc_dir = npc_dir
	end
end

function tag_infantry(npc_BUND)
	table.insert(infantry, {
		bundle_var = npc_BUND,
		root_var = npc_BUND.HumanoidRootPart,
		humanoid = npc_BUND.Humanoid,
		tar = nil,
		npc_dir = nil
	})
	
	for ind, bundle in pairs(infantry) do
		if bundle.humanoid == npc_BUND.Humanoid then
			bundle.humanoid.Died:Connect(function() destroy_find_client(bundle) end)
		end
	end 
end


function check_for_humanoid() --double checking if tags were not properly tagged
	for ind, tagz in pairs(CollectSV:GetTagged("Infantry")) do
		local isFound = false
		for bool, src in pairs(infantry) do
			if src.humanoid == tagz then
				isFound = true
			end
		end
		
		if not isFound then
			tag_infantry(tagz)
			create_path_for_npc()
		end
	end
end


CollectSV:GetInstanceAddedSignal("Infantry"):Connect(function(npc_BUND)--similar to "ChildAdded" but initializes to 
	tag_infantry(npc_BUND)
	create_path_for_npc()
end)

function run()
	for ind, tagz in pairs(infantry) do
		local tar = findTarget(tagz.bundle_var)
		local target_position = tar.HumanoidRootPart.Position
		local targetX, targetZ = target_position.X, target_position.Z

		local targetY = tagz.root_var.Position.Y 
		local ref_pos = Vector3.new(targetX, targetY, targetZ)
		local cframPoint: CFrame = CFrame.lookAt(tagz.bundle_var.aimer.Position , target_position)

		if tar then
			tagz.root_var.AlignOrientation.CFrame = CFrame.lookAt(tagz.root_var.Position, ref_pos)
		end
		tagz.bundle_var.aimer.FirePoint.CFrame = tagz.bundle_var.aimer.CFrame:ToObjectSpace(cframPoint)
	end
end

task.spawn(function()
	while task.wait(5) do
		for ind, tagz in pairs(infantry) do
			local tar = findTarget(tagz.bundle_var)
			if tar then
				tagz.npc_dir:Run(tar.HumanoidRootPart.Position)
			end
		end
	end
end)

check_for_humanoid()

ingame.Changed:Connect(function()
	if ingame.Value == true then
		game_evt = runSV.Heartbeat:Connect(run)
	else
		table.clear(infantry)
		game_evt:Disconnect()
	end
end)








--for ind, NPC in pairs(CollectSV:GetTagged("Infantry")) do --temporary, experimenting.
--	local HumanoidN = NPC.Humanoid
--	local HumanoidCAP = NPC:WaitForChild("HumanoidRootPart")
--	local runSV = game:GetService("RunService")
--	local isAlive = true
--	local ragdoll_req = replicatclient.game_remotez.ragdoll
--	local remain_BIND = replicatclient.game_remotez.BIND_remaining_val
--	local game_evt
--	local rotation = HumanoidCAP.AlignOrientation

--	local range_val = 20


--	--task.spawn(function()
--	--	for _, v: BasePart in ipairs(NPC:GetDescendants()) do
--	--		if v:IsA("BasePart") then
--	--			v:SetNetworkOwner(nil)
--	--		end
--	--	end
--	--end)

--	--local path_dir = directory_walker.new(NPC)
--	--path_dir.Visualize = false




--	local function findTarget()
--		local players = game.Players:GetPlayers()
--		local maxDistance = 5000
--		local nearestTarget

--		for index, player in pairs(players) do
--			if player.Character then
--				local tar = player.Character
--				local distance = (HumanoidCAP.Position - tar.HumanoidRootPart.Position).Magnitude

--				if distance < maxDistance then
--					nearestTarget = tar
--					maxDistance = distance
--				end
--			end
--		end

--		return nearestTarget
--	end

--	--local function detect_player_range()
--	--	local players = game.Players:GetPlayers()
--	--	local maxDistance = 3
--	--	local nearestTarget

--	--	for index, player in pairs(players) do
--	--		if player.Character then
--	--			local tar = player.Character
--	--			local distance = (HumanoidCAP.Position - tar.HumanoidRootPart.Position).Magnitude

--	--			if distance < maxDistance then
--	--				nearestTarget = tar
--	--				maxDistance = distance
--	--			end
--	--		end
--	--	end

--	--	return nearestTarget
--	--end




--	--local function trak()
--	--	local tar = findTarget()
--	--	local range_detect = detect_player_range()

--	--	if tar and tar.Humanoid.Health > 0 then
--	--		path_dir:Run(tar.HumanoidRootPart)
--	--	elseif not tar or tar.Humanoid.Health == 0 then
--	--		path_dir:Run(cloned_dir.shop.zone)
--	--	end

--	--	if range_detect then
--	--		HumanoidN.WalkSpeed = 0
--	--	else
--	--		HumanoidN.WalkSpeed = 16
--	--	end
--	--end

--	local last_tick = tick()

--	game_evt = runSV.Heartbeat:Connect(function()
--		local tar = findTarget()

--		if tar then
			
--		end
--	end)

--	local random_death_num = math.random(1, 2)



--	HumanoidN.Died:Connect(function()
--		ragdoll_req:FireAllClients(NPC)
--		remain_BIND:Fire()
--		game_evt:Disconnect()
--		task.wait(0.01)
--		--path_dir:Stop()

--		NPC:Destroy()
--	end)


--end
--OOP-ified code, used for handling n' spawn

local srv_storage = game:GetService("ServerStorage")
local replicatclient = game:GetService("ReplicatedStorage")
local replicatserver = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Stater = require(replicatclient.game_modular.Stater)
local SimplePath = require(replicatclient.game_modular.SimplePath)
local cooldown_modular = require(replicatclient.game_modular.Cooldown)


local NPC = {}
NPC.__index = NPC

function NPC:FindTarget(range)
	local closest_dist = range or 10000
	local tar = nil
	
	for _, plyr: Player in pairs(Players:GetPlayers()) do
		if plyr.Character then
			local dist = (self.Enemy.PrimaryPart.Position - plyr.Character.PrimaryPart.Position).Magnitude
			
			if dist < closest_dist and plyr.Character.Humanoid.Health ~= 0 then
				closest_dist = dist
				tar = plyr.Character
			end
		end
	end
	
	return tar, closest_dist
end


function NPC.new(Name: string)
	local self = setmetatable({}, NPC) -- create metatable and insert everything in function
	
	self.Enemy = srv_storage.ssrc_security_dir[Name]:Clone() -- clone the model, there is no "CollectionService" as it's awfully pain
	self.Stater = Stater.new(require(replicatserver.States[Name]), 0, self) -- State created along with instance, tick is where it updates
	self.SimplePath = SimplePath.new(self.Enemy)
	self.remote_rag = replicatclient.game_remotez.ragdoll
	self.spawn_point = workspace.spawn_point:GetChildren()
	self.rand_point = self.spawn_point[math.random(1, #self.spawn_point)]
	self.debounce = cooldown_modular.new(0.01)
	self.debounce_cloak = cooldown_modular.new(4)
	self.all_part = self.Enemy:GetChildren()
	
	self.Enemy.Parent = workspace.npc_fol
	self.Enemy.HumanoidRootPart:SetNetworkOwner(nil)
	self.Enemy:PivotTo(self.rand_point.CFrame)
	
	self.Stater:Start("Roaming")
	self.Enemy.Humanoid.Died:Connect(function()
		self.SimplePath:Stop()
		self.Stater:Destroy()
		task.wait(0.2)
		self.Enemy:Destroy()
	end)
	
	return self
end


return NPC

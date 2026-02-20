local cloaker = {}
local replicatclient = game:GetService("ReplicatedStorage")
local predict_modular = require(replicatclient.game_modular.predict_src)

function cloaker.Roaming(self)
	local tar = self:FindTarget(10000)
	local tar2 = self:FindTarget(100)
	
	if tar then
		local tar_pos = tar.PrimaryPart.Position
		self.SimplePath:Run(tar.PrimaryPart)
		self.Enemy.HumanoidRootPart.AlignOrientation.CFrame = CFrame.lookAt(self.Enemy.HumanoidRootPart.Position, Vector3.new(tar_pos.X, self.Enemy.HumanoidRootPart.Position.Y, tar_pos.Z))
	end
	self.Enemy.Humanoid.WalkSpeed -= 0.1
	self.Enemy.Humanoid.WalkSpeed = 24
	
	if tar2 then
		self.Stater:SetState("Run")
	end
	
	self.Enemy.Humanoid.Died:Connect(function()
		self.Enemy.HumanoidRootPart.death_pos.Value = self.Enemy.HumanoidRootPart.CFrame
		for ind, par in pairs(self.all_part) do
			if par:IsA("BasePart") then
				par.Transparency = 1
			end
		end
	end)
end

function cloaker.RoamingStart(self)
	self.Enemy.Head.idle:Play()
end

function cloaker.Run(self)
	local tar = self:FindTarget(10000)
	local tar2 = self:FindTarget(100)
	local tar_kick = self:FindTarget(10)

	
	if tar then
		local tar_pos = tar.PrimaryPart.Position
		self.SimplePath:Run(tar.PrimaryPart)
		self.Enemy.HumanoidRootPart.AlignOrientation.CFrame = CFrame.lookAt(self.Enemy.HumanoidRootPart.Position, Vector3.new(tar_pos.X, self.Enemy.HumanoidRootPart.Position.Y, tar_pos.Z))
	else
		self.Stater:SetState("Roaming")
	end
	
	if tar2 then
		self.Enemy.Humanoid.WalkSpeed -= 0.1
		self.Enemy.Humanoid.WalkSpeed = 55
	end
	
	if tar_kick then
		self.Stater:SetState("Kick")
	end
end

function cloaker.RunStart(self)
	self.debounce:Run(function()
		local tar2 = self:FindTarget(100)
		if tar2 then
			self.Enemy.Head.cloaker_scream:Play()
			self.Enemy.Head.cloaker_scream.Ended:Connect(function()
				self.Stater:SetState("Roaming")
			end)
			
		end
		
	end)
end

function cloaker.Kick(self)
	
end

function cloaker.KickStart(self)
	local tar_kick = self:FindTarget(5)
	self.debounce:Run(function()
		if tar_kick then
			self.Stater:SetState("Stun")
		else
			self.Stater:SetState("Roaming")
		end
	end)
end

function cloaker.Stun(self)
	
end

function cloaker.StunStart(self)
	local tar_kick = self:FindTarget(5)
	
	self.debounce_cloak:Run(function()
		tar_kick.Humanoid.Health = 0
		self.Enemy.Head.kick:Play()
		self.Enemy.Head.cloaker_scream:Stop()
		self.Enemy.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end)
	
	self.debounce_cloak.OnReady:Connect(function()
		print("Ready")
		self.Enemy.Humanoid:ChangeState(Enum.HumanoidStateType.Running)
		self.Stater:SetState("Roaming")
	end)
end





return cloaker
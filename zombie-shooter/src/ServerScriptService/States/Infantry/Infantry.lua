local infantry = {}
local replicatclient = game:GetService("ReplicatedStorage")
local predict_modular = require(replicatclient.game_modular.predict_src)

function infantry.Roaming(self)
	local tar = self:FindTarget(10000)
	if tar then
		local tar_pos = tar.PrimaryPart.Position
		local tar_VEL = tar.PrimaryPart.Velocity
		self.SimplePath:Run(tar.PrimaryPart)
		self.points = predict_modular:predict_player_pos(tar_pos, tar_VEL, 5000, self.Enemy.aimer.Position, self.Enemy.aimer.Velocity, 0)
		self.cfram = CFrame.lookAt(self.Enemy.aimer.Position, self.points)
		self.Enemy.aimer.FirePoint.CFrame = self.Enemy.aimer.CFrame:ToObjectSpace(self.cfram)
		self.Enemy.HumanoidRootPart.AlignOrientation.CFrame = CFrame.lookAt(self.Enemy.HumanoidRootPart.Position, Vector3.new(tar_pos.X, self.Enemy.HumanoidRootPart.Position.Y, tar_pos.Z))
		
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



return infantry

local module = {}

--// SERVICES

return function(Character, Impulse, WaitTime)
	--// VARIABLES
	local Torso = Character:WaitForChild('Torso')
	local Humanoid = Character:WaitForChild('Humanoid')
	local RagdollItems = script:FindFirstChild('RagdollItems')
	local Attachments = RagdollItems:FindFirstChild('Attachments')
	local BaseConstraint = RagdollItems:FindFirstChild('Constraint')
	local BaseCollision = RagdollItems:FindFirstChild('Collision Constraint')

	local HRP = Character:WaitForChild('HumanoidRootPart')
	local Head = Character:WaitForChild('Head')
	local LeftArm = Character:WaitForChild('Left Arm')
	local RightArm = Character:WaitForChild('Right Arm')
	local LeftLeg = Character:WaitForChild('Left Leg')
	local RightLeg = Character:WaitForChild('Right Leg')

	--// FUNCTIONS

	--/ Deletes all existing Motor6Ds
	local function DeleteJoints()

		Torso:FindFirstChild('Neck'):Destroy()
		Torso:FindFirstChild('Left Shoulder'):Destroy()
		Torso:FindFirstChild('Right Shoulder'):Destroy()
		Torso:FindFirstChild('Right Hip'):Destroy()
		Torso:FindFirstChild('Left Hip'):Destroy()

	end

	--/ Builds ready to initialize ragdoll on character
	local function BuildRagdoll()

		Attachments.N:Clone().Parent = Head
		Attachments.LA:Clone().Parent = LeftArm
		Attachments.RA:Clone().Parent = RightArm
		Attachments.LL2:Clone().Parent = LeftLeg
		Attachments.RL2:Clone().Parent = RightLeg
		Attachments.LL1:Clone().Parent = Torso
		Attachments.RL1:Clone().Parent = Torso

		local NeckConstraint = BaseConstraint:Clone()
		NeckConstraint.Name = ('Neck Constraint')
		NeckConstraint.Parent = HRP
		NeckConstraint.Attachment0 = Torso:FindFirstChild('NeckAttachment')
		NeckConstraint.Attachment1 = Head:FindFirstChild('N')

		local LeftArmConstraint = BaseConstraint:Clone()
		LeftArmConstraint.Name = ('Left Arm Constraint')
		LeftArmConstraint.Parent = HRP
		LeftArmConstraint.Attachment0 = Torso:FindFirstChild('LeftCollarAttachment')
		LeftArmConstraint.Attachment1 = LeftArm:FindFirstChild('LA')

		local RightArmConstraint = BaseConstraint:Clone()
		RightArmConstraint.Name = ('Right Arm Constraint')
		RightArmConstraint.Parent = HRP
		RightArmConstraint.Attachment0 = Torso:FindFirstChild('RightCollarAttachment')
		RightArmConstraint.Attachment1 = RightArm:FindFirstChild('RA')

		local RightLegConstraint = BaseConstraint:Clone()
		RightLegConstraint.Name = ('Right Leg Constraint')
		RightLegConstraint.Parent = HRP
		RightLegConstraint.Attachment0 = Torso:FindFirstChild('RL1')
		RightLegConstraint.Attachment1 = RightLeg:FindFirstChild('RL2')

		local LeftLegConstraint = BaseConstraint:Clone()
		LeftLegConstraint.Name = ('Left Leg Constraint')
		LeftLegConstraint.Parent = HRP
		LeftLegConstraint.Attachment0 = Torso:FindFirstChild('LL1')
		LeftLegConstraint.Attachment1 = LeftLeg:FindFirstChild('LL2')

	end

	local function Ragdoll()
		--/ Create proper collision and add velocity to torso for the best realism effect
		
		for _,v in pairs(HRP:GetChildren()) do
			if v:IsA("BodyGyro") or v:IsA("AlignOrientation") then
				v:Destroy()
			end
		end
		
		for _,v in pairs(Torso:GetChildren()) do
			if v:IsA("Motor6D") or v:IsA("Weld") then
				v:Destroy()
			end
		end
		
		if game:GetService("RunService"):IsClient() then
			local rootJoint = Instance.new("Motor6D")
			rootJoint.Parent = HRP
			rootJoint.Part0 = HRP
			rootJoint.Part1 = Torso
		end
		
		for _,v in pairs(Character:GetDescendants()) do
			if v:IsA("Script") or v:IsA("LocalScript") or v:IsA("ModuleScript") or v:IsA("BillboardGui") or v:IsA("Sound") then
				v:Destroy()
			elseif v.Name == "AlignRotPart" or v:IsA("AlignOrientation") or v.Name == "RotTarget" then
				v:Destroy()
			end
		end
		
		HRP.Anchored = false
		
		local Collision1 = BaseCollision:Clone()
		Collision1.Parent = HRP
		Collision1.Part0 = HRP
		Collision1.Part1 = Torso

		local Collision2 = BaseCollision:Clone()
		Collision2.Parent = HRP
		Collision2.Part0 = HRP
		Collision2.Part1 = Head

		local Collision3 = BaseCollision:Clone()
		Collision3.Parent = HRP
		Collision3.Part0 = HRP
		Collision3.Part1 = LeftArm

		local Collision4 = BaseCollision:Clone()
		Collision4.Parent = HRP
		Collision4.Part0 = HRP
		Collision4.Part1 = RightArm

		local Collision5 = BaseCollision:Clone()
		Collision5.Parent = HRP
		Collision5.Part0 = HRP
		Collision5.Part1 = LeftLeg

		local Collision6 = BaseCollision:Clone()
		Collision6.Parent = HRP
		Collision6.Part0 = HRP
		Collision6.Part1 = RightLeg

		LeftArm.CanCollide = true
		RightArm.CanCollide = true
		LeftLeg.CanCollide = true
		RightLeg.CanCollide = true
		
		Humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)
		Humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		--Humanoid:SetStateEnabled(Enum.HumanoidStateType.RunningNoPhysics, false)
		
		HRP:ApplyImpulse(HRP:GetVelocityAtPosition(HRP.Position) + Impulse)
		HRP:ApplyAngularImpulse(Vector3.new(math.random(-1000,1000), math.random(-1000,1000), math.random(-1000,1000)))
	end

	--// CONNECTIONS

	BuildRagdoll()
	DeleteJoints()

	--// Connect the Ragdoll function to the Humanoid.Died event
	Ragdoll()
end
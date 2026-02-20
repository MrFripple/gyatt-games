local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")


local Modules = ReplicatedStorage:WaitForChild("Modules")
local Events = ReplicatedStorage:WaitForChild("Events")

local npcShoot = Events.npcShoot
local SettingModifier = require(Modules.SettingModifier)

local bundle = script.Parent
local Humanoid = bundle:WaitForChild("Humanoid")
local HumanoidRootPart = bundle:WaitForChild("HumanoidRootPart")
local Head	= bundle:WaitForChild("aimer")
local Torso	= bundle:WaitForChild("UpperTorso")
local idle_anim = Humanoid.Animator:LoadAnimation(bundle.Animation)
local fire_anim = Humanoid.Animator:LoadAnimation(bundle.fire_anim)
local reload_anim = Humanoid.Animator:LoadAnimation(bundle.reload_anim)


idle_anim:Play()

local Module = require(script.Setting)
local ConditionableMods = require(script.ConditionableMods)

local Enabled = true
local Ammo = Module.Ammo
local ShootCounts = Module.ShootCounts

local function IsAlive()
	return (Humanoid and Humanoid.Parent and Humanoid:GetState() ~= Enum.HumanoidStateType.Dead)
end

local function reload()
	reload_anim:Play()
	task.wait(0.4)
	bundle.Head.infantry_reload:Play()
	task.wait(1.8)
	Ammo = 30
end

local function canSeeTarget(target)
	local origin = bundle.HumanoidRootPart.Position
	local direction = (target.HumanoidRootPart.Position - bundle.HumanoidRootPart.Position).unit * 5000
	local ray = Ray.new(origin, direction)

	local hit, pos = workspace:FindPartOnRay(ray, bundle)


	if hit then
		if hit:IsDescendantOf(target) then
			return true
		end
	else
		return false
	end
end

local function findTarget()
	local players = game.Players:GetPlayers()
	local maxDistance = 5000
	local nearestTarget

	for index, player in pairs(players) do
		if player.Character then
			local tar = player.Character
			local distance = (HumanoidRootPart.Position - tar.HumanoidRootPart.Position).Magnitude

			if distance < maxDistance and canSeeTarget(tar) then
				nearestTarget = tar
				maxDistance = distance
			end
		end
	end

	return nearestTarget
end

while IsAlive() do
	task.wait()
	
	local tar = findTarget()
	if tar then
		if Enabled then
			Enabled = false
			if Module.ChargedShotEnabled then
				Head.ChargeSound:Play()
				task.wait(Module.ChargingTime)
			end
			local ModNames
			local TempModule = Module
			if ConditionableMods then
				for j, k in pairs(TempModule.Conditions) do
					if ConditionableMods[j] and ConditionableMods[j](Head, Humanoid, Ammo, Module.Ammo, ShootCounts) then
						TempModule = SettingModifier(TempModule, {k})
						if not ModNames then
							ModNames = {}
						end
						if not ModNames["Conditions"] then
							ModNames["Conditions"] = {}
						end
						table.insert(ModNames["Conditions"], j)
					end
				end
			end
			for i = 1, (TempModule.BurstFireEnabled and TempModule.BulletPerBurst or 1) do
				if ModNames and ModNames["ConditionsInIndividualShot"] then
					ModNames["ConditionsInIndividualShot"] = nil
				end
				local TempModule2 = TempModule
				if ConditionableMods then
					for j, k in pairs(TempModule2.ConditionsInIndividualShot) do
						if ConditionableMods[j] and ConditionableMods[j](Head, Humanoid, Ammo, Module.Ammo, ShootCounts) then
							TempModule2 = SettingModifier(TempModule2, {k})
							if not ModNames then
								ModNames = {}
							end
							if not ModNames["ConditionsInIndividualShot"] then
								ModNames["ConditionsInIndividualShot"] = {}
							end
							table.insert(ModNames["ConditionsInIndividualShot"], j)
						end
					end
				end
				local Directions = {}
				if ModNames and ModNames["ConditionsInIndividualBullet"] then
					ModNames["ConditionsInIndividualBullet"] = nil
				end
				for ii = 1, (TempModule2.ShotgunEnabled and TempModule2.BulletPerShot or 1) do
					local BulletId = "Bullet_"..HttpService:GenerateGUID()
					local TempModule3 = TempModule2
					if ConditionableMods then
						for j, k in pairs(TempModule3.ConditionsInIndividualBullet) do
							if ConditionableMods[j] and ConditionableMods[j](Head, Humanoid, Ammo, Module.Ammo, ShootCounts) then
								TempModule3 = SettingModifier(TempModule3, {k})
								if not ModNames then
									ModNames = {}
								end
								if not ModNames["ConditionsInIndividualBullet"] then
									ModNames["ConditionsInIndividualBullet"] = {}
									ModNames["ConditionsInIndividualBullet"][BulletId] = {}
								end
								table.insert(ModNames["ConditionsInIndividualBullet"][BulletId], j)
							end
						end
					end

					local Spread = TempModule3.Spread * 10
					local cframe = Head.FirePoint.WorldCFrame
					if TempModule3.ShotgunPattern and #TempModule3.SpreadPattern > 0 then
						local X, Y = TempModule3.SpreadPattern[ii][1], TempModule3.SpreadPattern[ii][2]
						cframe = cframe * CFrame.Angles(math.rad(Spread * Y / 50), math.rad(Spread * X / 50), 0)
					else
						cframe = cframe * CFrame.Angles(math.rad(math.random(-Spread, Spread) / 50), math.rad(math.random(-Spread, Spread) / 50), 0)
					end
					local Direction	= cframe.LookVector
					table.insert(Directions, {Direction, BulletId})
				end
				--FIRE
				local FireSound = Head:FindFirstChild(TempModule2.FireSound)
				if FireSound then
					FireSound:Play()
				end
				npcShoot:Fire(Head, Head, Directions, Head.FirePoint, Head.MuzzlePoint,
					{
						ChargeLevel = 0,
						LockedEntity = nil, --(TempModule2.LockOnOnHovering and TempModule2.ShootType ~= "Hitscan") and Target.Value.Parent or nil
						MousePosition = nil,
						NPCData = {
							Module = script.Setting,
							ModData = {
								ModNames = ModNames,
							}
						}
					}
				)
				Ammo = Ammo - 1
				ShootCounts = ShootCounts - 1
				if ShootCounts <= 0 then
					ShootCounts = TempModule2.ShootCounts
				end
				if TempModule2.BurstFireEnabled then
					task.wait(TempModule2.BurstRate)
				end
				
				if Ammo == 0 then
					reload()
				end
			end
			task.wait(TempModule.FireRate)
			Enabled = true
		end
	end
end


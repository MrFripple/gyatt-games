local MeleeHandler = {}

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Camera = Workspace.CurrentCamera

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local AudioHandler = require(Modules.AudioHandler)
local Utilities = require(Modules.Utilities)
local Thread = Utilities.Thread
local CloneTable = Utilities.CloneTable
local CreatePacket, DecodePacket = unpack(Utilities.DataPacket)

local VisualizeMeleeEffect = Remotes.VisualizeMeleeEffect

-- Properties
local OptimalEffects = false
local RenderDistance = 400
local ScreenCullingEnabled = true

local function CanShowEffects(Position)
	if ScreenCullingEnabled then
		local _, OnScreen = Camera:WorldToScreenPoint(Position)
		return OnScreen and (Position - Camera.CFrame.p).Magnitude <= RenderDistance
	end
	return (Position - Camera.CFrame.p).Magnitude <= RenderDistance
end

local function AddressTableValue(Value)
	if Value ~= nil and Value[1] ~= nil then
		if tonumber(Value[1]) ~= nil and tonumber(Value[2]) ~= nil then
			return Random.new():NextNumber(Value[1], Value[2])
		elseif tonumber(Value[2]) == nil then
			return Value[1]
		end
	end
end

local function MakeHitEffect(CF, HitEffectData)
	local Attachment = Instance.new("Attachment")
	Attachment.CFrame = CF
	Attachment.Parent = Workspace.Terrain

	if HitEffectData[2] then
		for i, v in pairs(HitEffectData[2]:GetChildren()) do
			if v.ClassName == "ParticleEmitter" then
				local Count = 1
				local Particle = v:Clone()
				Particle.Parent = Attachment
				if Particle:FindFirstChild("EmitCount") then
					Count = Particle.EmitCount.Value
				end
				Thread:Delay(0.01, function()
					if OptimalEffects then
						local QualityLevel = UserSettings().GameSettings.SavedQualityLevel
						if QualityLevel == Enum.SavedQualitySetting.Automatic then
							local Compressor = 1 / 2
							Particle:Emit(Count * Compressor)
						else
							local Compressor = QualityLevel.Value / 21
							Particle:Emit(Count * Compressor)
						end
					else
						Particle:Emit(Count)
					end
					Debris:AddItem(Particle, Particle.Lifetime.Max)
				end)
			end
		end				
	end

	if HitEffectData[1] then
		local Sound = HitEffectData[1][Random.new():NextInteger(1, #HitEffectData[1])]
		if Sound ~= nil then
			AudioHandler:PlayAudio(
				{
					Instance = Sound[1],
					Origin = Attachment,
					SoundDelay = AddressTableValue(Sound[2])
				},
				nil, nil, true)
		end
	end

	Debris:AddItem(Attachment, 10)
end

function MeleeHandler:VisualizeMeleeEffect(Position, CF, EffectData, Replicate)
	if Replicate then 
		VisualizeMeleeEffect:FireServer(Position, CF, CreatePacket(CloneTable(EffectData)))
	else
		EffectData = DecodePacket(EffectData)
	end
	if CanShowEffects(Position) then
		MakeHitEffect(CF, EffectData)
	end
end

return MeleeHandler
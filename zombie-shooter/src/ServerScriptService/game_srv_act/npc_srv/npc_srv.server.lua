local srv_storag = game:GetService("ServerStorage")
local replicatclient = game:GetService("ReplicatedStorage")
local replicatserver = game:GetService("ServerScriptService")
local remaining_val = srv_storag.Remaining
local BIND_call_npc = replicatclient.game_remotez.BIND_call_npc
local OOPmodular = require(replicatserver.infantry_srv_act.NPC)
local game_modular = require(replicatserver.game_srv_act.rnd_srv.gamesrc_modular)

-- Create boss remotes if missing
local game_remotez = replicatclient.game_remotez

local function ensure_remote(name)
	local existing = game_remotez:FindFirstChild(name)
	if not existing then
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = game_remotez
		return remote
	end
	return existing
end

local boss_health_remote = ensure_remote("boss_health_update")
local boss_spawn_remote  = ensure_remote("boss_spawned")
local boss_died_remote   = ensure_remote("boss_died")

-- Boss configuration
local BOSS_MODEL_NAME       = "BrainrotBoss"
local BOSS_BASE_HP          = 500
local BOSS_HP_PER_CYCLE     = 250  -- +250 HP per boss cycle (wave 10, 20, 30...)
local BOSS_WALK_SPEED       = 10
local BOSS_SCALE_BASE       = 1.5
local BOSS_SCALE_PER_CYCLE  = 0.1  -- grows slightly each cycle

local function scale_humanoid(humanoid: Humanoid, scale: number)
	local names = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }
	for _, name in names do
		local val = humanoid:FindFirstChild(name)
		if val then
			val.Value *= scale
		end
	end
end

local function setup_boss(boss_model: Model, wave: number): Model
	local boss_cycle = math.max(1, math.floor(wave / 10))
	local boss_hp = BOSS_BASE_HP + (BOSS_HP_PER_CYCLE * (boss_cycle - 1))
	local scale = BOSS_SCALE_BASE + (BOSS_SCALE_PER_CYCLE * (boss_cycle - 1))

	local humanoid = boss_model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = boss_hp
		humanoid.Health = boss_hp
		humanoid.WalkSpeed = BOSS_WALK_SPEED

		scale_humanoid(humanoid, scale)

		humanoid.HealthChanged:Connect(function(new_health)
			boss_health_remote:FireAllClients(new_health, humanoid.MaxHealth)
		end)

		humanoid.Died:Connect(function()
			boss_died_remote:FireAllClients()
		end)
	end

	return boss_model
end

BIND_call_npc.Event:Connect(function()
	local infantry_count, cloaker_count, is_boss_wave = game_modular:get_wave_enemy_counts()
	local wave = game_modular:get_wave()

	-- Spawn regular enemies
	for _ = 1, infantry_count do
		OOPmodular.new("Infantry")
	end
	for _ = 1, cloaker_count do
		OOPmodular.new("Cloaker")
	end

	-- Spawn boss on boss waves
	if is_boss_wave then
		local boss_template = srv_storag.ssrc_security_dir:FindFirstChild(BOSS_MODEL_NAME)
		if boss_template then
			local spawn_points = workspace.spawn_point:GetChildren()
			local boss_clone = boss_template:Clone()
			boss_clone = setup_boss(boss_clone, wave)
			boss_clone.Name = "BOSS_" .. BOSS_MODEL_NAME
			boss_clone.Parent = workspace.npc_fol

			local pick = spawn_points[math.random(1, #spawn_points)]
			if boss_clone.PrimaryPart then
				boss_clone:PivotTo(pick.CFrame)
			else
				local root = boss_clone:FindFirstChild("HumanoidRootPart")
				if root then
					boss_clone.PrimaryPart = root
					boss_clone:PivotTo(pick.CFrame)
				end
			end

			boss_spawn_remote:FireAllClients(BOSS_MODEL_NAME, wave)
		else
			warn("[npc_srv] Boss model '" .. BOSS_MODEL_NAME .. "' not found in ServerStorage.ssrc_security_dir")
		end
	end

	remaining_val.Value = #workspace.npc_fol:GetChildren()
end)

local work_sc = game:GetService("Workspace")
local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local replicatserver = game:GetService("ServerScriptService")
local srv_storag = game:GetService("ServerStorage")

local npc_fol = workspace.npc_fol
local remaining_val = srv_storag.Remaining
local value = replicatclient.timer
local ingame = replicatclient.in_rnd
local ingame2 = replicatclient.in_game_rnd
local remote_wave_clear = replicatclient.game_remotez.wave_clear
local game_modular = require(script.gamesrc_modular)
local lobby = replicatclient.game_remotez.lobby_remote
local BIND_call = replicatclient.game_remotez.BIND_call_npc

local music_inter = work_sc.Music
local action_snd = work_sc.action_music

-- Coin drop config
local COIN_DROP_BASE          = 5
local COIN_DROP_VARIANCE      = 3
local BOSS_COIN_DROP          = 100
local BOSS_COIN_PER_CYCLE     = 50
local WAVE_CLEAR_BONUS_BASE   = 20
local WAVE_CLEAR_BONUS_PER_WAVE = 10

-- Coin drop remote for client VFX
local game_remotez = replicatclient.game_remotez
local coin_drop_remote = game_remotez:FindFirstChild("coin_drop")
if not coin_drop_remote then
	coin_drop_remote = Instance.new("RemoteEvent")
	coin_drop_remote.Name = "coin_drop"
	coin_drop_remote.Parent = game_remotez
end

-- Wave transition debounce (fixes race condition Bug #1)
local wave_transitioning = false

-- Leaderstats + player setup
playerSV.PlayerAdded:Connect(function(plyr_crv)
	local leaderstats = plyr_crv:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = plyr_crv
	end

	if not leaderstats:FindFirstChild("Scraps") then
		local scraps = Instance.new("IntValue")
		scraps.Name = "Scraps"
		scraps.Value = 0
		scraps.Parent = leaderstats
	end

	if not leaderstats:FindFirstChild("Kills") then
		local kills = Instance.new("IntValue")
		kills.Name = "Kills"
		kills.Value = 0
		kills.Parent = leaderstats
	end

	local cfram = Instance.new("CFrameValue")
	cfram.Value = CFrame.new()
	cfram.Name = "death_pos"
	cfram.Parent = plyr_crv

	if ingame.Value == true then
		plyr_crv.RespawnLocation = work_sc.inmap
		plyr_crv:LoadCharacter()
	else
		plyr_crv.RespawnLocation = work_sc.lobby
		plyr_crv:LoadCharacter()
	end
end)

-- Coin award helper
local function award_coins(player: Player, amount: number, position: Vector3?)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then return end
	local scraps = leaderstats:FindFirstChild("Scraps")
	if not scraps then return end
	scraps.Value += amount
	if position then
		coin_drop_remote:FireClient(player, amount, position)
	end
end

local function get_kill_reward(npc_model: Model): number
	if string.find(npc_model.Name, "BOSS_") then
		local wave = game_modular:get_wave()
		local boss_cycle = math.max(1, math.floor(wave / 10))
		return BOSS_COIN_DROP + (BOSS_COIN_PER_CYCLE * (boss_cycle - 1))
	end
	local variance = math.random(-COIN_DROP_VARIANCE, COIN_DROP_VARIANCE)
	return math.max(1, COIN_DROP_BASE + variance)
end

-- NPC killed: decrement count + award coins
npc_fol.ChildRemoved:Connect(function(npc_model)
	-- Clamp to prevent going negative (fixes Bug #7)
	remaining_val.Value = math.max(0, remaining_val.Value - 1)

	local reward = get_kill_reward(npc_model)

	local position: Vector3? = nil
	local primary = npc_model.PrimaryPart
	if primary then
		position = primary.Position
	else
		for _, part in npc_model:GetDescendants() do
			if part:IsA("BasePart") then
				position = part.Position
				break
			end
		end
	end

	local last_damager_name = npc_model:GetAttribute("LastDamager")
	if last_damager_name then
		local killer = playerSV:FindFirstChild(last_damager_name)
		if killer then
			award_coins(killer, reward, position)
			local kills = killer:FindFirstChild("leaderstats")
				and killer.leaderstats:FindFirstChild("Kills")
			if kills then
				kills.Value += 1
			end
		end
	else
		-- No attribution — split among all players
		local players = playerSV:GetPlayers()
		if #players > 0 then
			local split = math.max(1, math.floor(reward / #players))
			for _, plyr in players do
				award_coins(plyr, split, position)
			end
		end
	end
end)

-- Wave clear: server owns the transition (fixes race condition Bug #1)
remaining_val.Changed:Connect(function()
	if remaining_val.Value == 0 and ingame.Value == true and not wave_transitioning then
		wave_transitioning = true
		action_snd:Stop()
		remote_wave_clear:FireAllClients()
		ingame2.Value = false

		-- Wave clear bonus for all players
		local wave = game_modular:get_wave()
		local bonus = WAVE_CLEAR_BONUS_BASE + (WAVE_CLEAR_BONUS_PER_WAVE * wave)
		for _, plyr in playerSV:GetPlayers() do
			award_coins(plyr, bonus)
		end

		-- Wait for client animations then advance (server drives the loop)
		task.wait(6)
		wave_transitioning = false
		game_modular:intermission_rnd()
	end

	if ingame.Value == false then
		action_snd:Stop()
	end
end)

ingame2.Changed:Connect(function(bool)
	if bool == true then
		BIND_call:Fire()
		action_snd:Play()
	else
		action_snd:Stop()
	end
end)

-- Client fires wave_clear back — no-op now (server drives transitions)
-- Kept as stub so the remote doesn't error on the client side
remote_wave_clear.OnServerEvent:Connect(function()
	-- intentionally empty — server now owns wave transitions
end)

-- Individual player returns to lobby — does NOT reset the game (fixes Bug #3)
lobby.OnServerEvent:Connect(function(plyr)
	plyr.RespawnLocation = work_sc.lobby
	plyr:LoadCharacter()
end)

game_modular:intermission_lobby()

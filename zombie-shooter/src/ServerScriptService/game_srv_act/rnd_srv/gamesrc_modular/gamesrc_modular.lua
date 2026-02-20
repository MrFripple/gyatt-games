local collectSV = game:GetService("CollectionService")
local srv_storag = game:GetService("ServerStorage")
local replicatclient = game:GetService("ReplicatedStorage")
local smodule = {}

local work_sc = game:GetService("Workspace")
local playerSV = game:GetService("Players")
local replicatserver = game:GetService("ServerScriptService")

local npc_fol = workspace.npc_fol
local intermission_pak = replicatserver.intermission:GetChildren()
local music_pak = replicatserver.music_list:GetChildren()
local remaining_val = srv_storag.Remaining
local value = replicatclient.timer
local ingame = replicatclient.in_rnd
local ingame2 = replicatclient.in_game_rnd
local remote = replicatclient.game_remotez.music
local remote_wave = replicatclient.game_remotez.round_start
local remote_wave_clear = replicatclient.game_remotez.wave_clear
local remote_act = replicatclient.game_remotez.music_act
local lobby = replicatclient.game_remotez.lobby_remote
local BIND_call = replicatclient.game_remotez.BIND_call_npc

local music_inter = work_sc.Music
local action_snd = work_sc.action_music

-- Wave state
local current_wave = srv_storag:FindFirstChild("CurrentWave")
if not current_wave then
	current_wave = Instance.new("IntValue")
	current_wave.Name = "CurrentWave"
	current_wave.Value = 0
	current_wave.Parent = srv_storag
end

-- Replicated wave value so clients can read it
local wave_display = replicatclient:FindFirstChild("CurrentWave")
if not wave_display then
	wave_display = Instance.new("IntValue")
	wave_display.Name = "CurrentWave"
	wave_display.Value = 0
	wave_display.Parent = replicatclient
end

-- Difficulty scaling config
local BASE_INFANTRY = 4        -- wave 1 starts with 4 infantry
local BASE_CLOAKER = 2         -- and 2 cloakers
local INFANTRY_PER_WAVE = 2   -- +2 infantry each wave
local CLOAKER_PER_WAVE = 1    -- +1 cloaker each wave
local BOSS_WAVE_INTERVAL = 10 -- boss every 10 waves

function smodule:get_wave()
	return current_wave.Value
end

function smodule:get_wave_enemy_counts()
	local wave = current_wave.Value
	local infantry = BASE_INFANTRY + (INFANTRY_PER_WAVE * (wave - 1))
	local cloaker = BASE_CLOAKER + (CLOAKER_PER_WAVE * (wave - 1))
	local is_boss_wave = (wave % BOSS_WAVE_INTERVAL == 0)
	return infantry, cloaker, is_boss_wave
end

function smodule:intermission_rnd()
	-- Increment wave
	current_wave.Value += 1
	wave_display.Value = current_wave.Value

	local wave_num = current_wave.Value
	local _infantry, _cloaker, is_boss = smodule:get_wave_enemy_counts()

	-- Pick music
	local inter_music_snd = intermission_pak[math.random(1, #intermission_pak)]
	local action_music_snd = music_pak[math.random(1, #music_pak)]
	action_snd.SoundId = action_music_snd.SoundId
	music_inter.SoundId = inter_music_snd.SoundId
	music_inter:Play()

	-- Countdown (longer before boss waves)
	local countdown = is_boss and 15 or 10
	for i = countdown, 0, -1 do
		if is_boss then
			value.Value = "BOSS INCOMING - Wave " .. wave_num .. " in " .. i
		else
			value.Value = "Wave " .. wave_num .. " - Intermission: " .. i
		end
		task.wait(1)
	end

	-- Fire wave start to all clients with wave number and boss flag
	for _, crv in pairs(playerSV:GetPlayers()) do
		remote_wave:FireClient(crv, wave_num, is_boss)
	end

	music_inter:Stop()
	task.wait(5.5)
	ingame2.Value = true
end

function smodule:intermission_lobby()
	-- Reset wave counter on new game
	current_wave.Value = 0
	wave_display.Value = 0

	for i = 30, 0, -1 do
		value.Value = "WARM-UP " .. i .. " seconds"
		task.wait(1)
	end
	work_sc.alert:Play()
	task.wait(4)
	for _, plyr in pairs(playerSV:GetPlayers()) do
		plyr.RespawnLocation = work_sc.inmap
		plyr:LoadCharacter()
	end
	replicatclient.in_rnd.Value = true
	smodule:intermission_rnd()
end

return smodule

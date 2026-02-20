local replicatclient = game:GetService("ReplicatedStorage")
local tweenSV = game:GetService("TweenService")


local TINFO = TweenInfo.new(0.4, Enum.EasingStyle.Cubic, Enum.EasingDirection.In)
local TINFO2 = TweenInfo.new(1, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
local TINFO4 = TweenInfo.new(0.1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
local TINFO3 = TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)

local remote = replicatclient.game_remotez.music
local wave_begin_remot = replicatclient.game_remotez.round_start
local wave_begin_music = replicatclient.game_remotez.music_act
local timer = replicatclient.timer
local wave_clear = replicatclient.game_remotez.wave_clear

local GUI = script.Parent
local txt = GUI.txt
local resv_txt = GUI.resv_txt
local txt_stroke = txt.UIStroke
local resv_txt_stroke = resv_txt.UIStroke
local status_txt = GUI.status
local wave_indi = GUI.wave_indicator

local hit_snd = GUI.hit
local music_snd = GUI.wave_complete
local music1_snd = GUI.wave_start

local rot_anim = tweenSV:Create(txt, TINFO, {Rotation = 0})
local rot_anim2 = tweenSV:Create(resv_txt, TINFO, {Rotation = 0})

local rot_status = tweenSV:Create(wave_indi, TINFO4, {Rotation = 0})

local fade_anim = tweenSV:Create(txt, TINFO, {TextTransparency = 0})
local fade_anim2 = tweenSV:Create(resv_txt, TINFO, {TextTransparency = 0})

local fade_animX = tweenSV:Create(txt, TINFO3, {TextTransparency = 1})
local fade_animX2 = tweenSV:Create(resv_txt, TINFO3, {TextTransparency = 1})

local rot_stroke_anim = tweenSV:Create(txt_stroke, TINFO, {Transparency = 0})
local rot_stroke_anim2 = tweenSV:Create(resv_txt_stroke, TINFO, {Transparency = 0})

local rot_stroke_animX = tweenSV:Create(txt_stroke, TINFO3, {Transparency = 1})
local rot_stroke_animX2 = tweenSV:Create(resv_txt_stroke, TINFO3, {Transparency = 1})

-- size

local size_anim = tweenSV:Create(txt, TINFO, {Size = UDim2.fromScale(0.421, 0.082)})
local size_anim2 = tweenSV:Create(resv_txt, TINFO, {Size = UDim2.fromScale(0.311, 0.061)})
local size_anim3 = tweenSV:Create(resv_txt, TINFO2, {Size = UDim2.fromScale(0.35, 0.078)})
local size_anim4 = tweenSV:Create(wave_indi, TINFO4, {Size = UDim2.fromScale(0.421, 0.082)})

wave_clear.OnClientEvent:Connect(function()
	music_snd:Play()
	txt.Rotation = math.random(-60,60)
	resv_txt.Rotation = math.random(-60,60)
	txt.Size = UDim2.fromScale(0.75, 0.147)
	resv_txt.Size = UDim2.fromScale(1.015, 0.199)
	
	txt.TextTransparency = 1
	resv_txt.TextTransparency = 1
	txt_stroke.Transparency = 1
	resv_txt_stroke.Transparency = 1
	task.wait(0.4)
	
	rot_stroke_anim:Play()
	rot_anim:Play()
	fade_anim:Play()
	size_anim:Play()
	task.wait(0.2)
	
	rot_anim2:Play()
	size_anim2:Play()
	rot_stroke_anim2:Play()
	fade_anim2:Play()
	task.wait(0.8)
	
	size_anim3:Play()
	task.wait(4)
	fade_animX:Play()
	fade_animX2:Play()
	rot_stroke_animX:Play()
	rot_stroke_animX2:Play()
end)

rot_stroke_animX.Completed:Connect(function()
	wave_clear:FireServer()
end)

rot_anim.Completed:Connect(function()
	hit_snd:Play()
end)

rot_anim2.Completed:Connect(function()
	hit_snd:Play()
end)

timer.Changed:Connect(function()
	status_txt.Text = timer.Value
	if status_txt.Visible ~= true then
		status_txt.Visible = true
	end
end)


remote.OnClientEvent:Connect(function()
	status_txt.Visible = true
end)

wave_begin_remot.OnClientEvent:Connect(function()
	wave_indi.Rotation = math.random(-60, 60)
	wave_indi.Size = UDim2.fromScale(0.538, 0.105)
	wave_indi.Visible = true
	status_txt.Visible = false
	
	size_anim4:Play()
	music1_snd:Play()
	rot_status:Play()
	task.wait(7)
	wave_indi.Visible = false
end)


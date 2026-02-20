local music_1 = script.Parent["Convenience Store"]
local music_2 = script.Parent["New Store"]

music_1:Play()

music_1.Ended:Connect(function()
	music_2:Play()
end)

music_2.Ended:Connect(function()
	music_1:Play()
end)
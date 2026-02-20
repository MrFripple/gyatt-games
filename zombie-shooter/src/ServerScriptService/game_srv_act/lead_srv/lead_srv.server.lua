local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local remote_request = replicatclient.game_remotez.give_tools

playerSV.PlayerAdded:Connect(function(plyr_crv)
	local folder_pak = Instance.new("Folder")
	folder_pak.Name = "leaderstats"
	folder_pak.Parent = plyr_crv
	
	local scrap_val = Instance.new("NumberValue")
	scrap_val.Name = "Scraps"
	scrap_val.Value = 50
	scrap_val.Parent = folder_pak
end)

remote_request.OnServerEvent:Connect(function(plyr_crv, item, price)
	if not plyr_crv then return end
	if not item then return end
	if not price then return end
	
	if plyr_crv.leaderstats.Scraps.Value >= tonumber(price) then
		local item_pak = replicatclient.item_pak_00[item]:Clone()
		local item_pak_starter = replicatclient.item_pak_00[item]:Clone()
		item_pak.Parent = plyr_crv.Backpack
		item_pak_starter.Parent = plyr_crv.StarterGear
		
		plyr_crv.leaderstats.Scraps.Value -= tonumber(price)
	end
end)
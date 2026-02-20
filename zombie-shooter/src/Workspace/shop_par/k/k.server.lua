local replicatclient = game:GetService("ReplicatedStorage")

local part = script.Parent
local proxy_dir = part.proxy_butonz
local remote = replicatclient.game_remotez.shop_open

proxy_dir.Triggered:Connect(function(plyr_crv)
	remote:FireClient(plyr_crv)
end)
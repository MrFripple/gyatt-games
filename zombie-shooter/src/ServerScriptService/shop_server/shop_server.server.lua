-- shop_server.server.lua
-- Server-authoritative shop validation (fixes client-side price exploit Bug #2)
-- Place in ServerScriptService > shop_server
local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local srv_storag = game:GetService("ServerStorage")

local give_tools = replicatclient.game_remotez:WaitForChild("give_tools")

-- Server-authoritative price table — clients cannot manipulate these
local SHOP_PRICES: { [string]: number } = {
	-- Add your shop items here with their real prices
	-- ["Shotgun"]  = 100,
	-- ["Rifle"]    = 150,
	-- ["Medkit"]   = 50,
	-- ["Barricade"] = 75,
}

give_tools.OnServerEvent:Connect(function(player: Player, item_name: string)
	-- Validate item exists in price table
	local price = SHOP_PRICES[item_name]
	if not price then
		warn("[shop_server] Invalid item requested by " .. player.Name .. ": " .. tostring(item_name))
		return
	end

	-- Validate player has enough Scraps (server-side check)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then return end
	local scraps = leaderstats:FindFirstChild("Scraps")
	if not scraps or scraps.Value < price then return end

	-- Check player doesn't already own the item
	if player.Backpack:FindFirstChild(item_name) then return end
	if player.Character and player.Character:FindFirstChild(item_name) then return end

	-- Deduct and grant
	scraps.Value -= price
	local tool_template = srv_storag:FindFirstChild("shop_tools")
		and srv_storag.shop_tools:FindFirstChild(item_name)
	if tool_template then
		local tool_clone = tool_template:Clone()
		tool_clone.Parent = player.Backpack
	else
		warn("[shop_server] Tool model '" .. item_name .. "' not found in ServerStorage.shop_tools")
	end
end)

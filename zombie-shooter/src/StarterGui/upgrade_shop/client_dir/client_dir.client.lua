local playerSV = game:GetService("Players")
local replicatclient = game:GetService("ReplicatedStorage")
local remote_fol = replicatclient.game_remotez
local GUI = script.Parent
local player_crv = playerSV.LocalPlayer

local remote_req = remote_fol.give_tools
local remote_req2 = remote_fol.shop_open
local main_dir = GUI.main_dir
local green_butonz = main_dir.buy_butonz
local image = main_dir.image
local info_dir = main_dir.info_dir
local name_dir = main_dir.name_dir
local price_dir = main_dir.price


local invalid = false
local debouncr = false

local function error_on_act()
	invalid = true
	green_butonz.Text = "ERR: 103"
	info_dir.Text = ""
	image.Image = ""
	price_dir.Text = "???"
end

local function assign_data(butonz)
	if not butonz:FindFirstChild("price") or not butonz:FindFirstChild("image") or not butonz:FindFirstChild("name") or not butonz:FindFirstChild("info") then error_on_act() end
	if butonz:FindFirstChild("price") and butonz:FindFirstChild("image") and butonz:FindFirstChild("name") and butonz:FindFirstChild("info") then
		invalid = false
		green_butonz.Text = "BUY"
		price_dir.Text = butonz.price.Value
		info_dir.Text = butonz.info.Value
		image.Image = butonz.image.Value
		name_dir.Text = butonz.name.Value
	end
end

local function not_enough(ind)
	if not debouncr then
		debouncr = true
		ind.Text = "---"
		task.wait(1)
		if invalid == false then
			ind.Text = "BUY"
		end
		debouncr = false
	end
end

local function owned_item(ind)
	if not debouncr then
		debouncr = true
		ind.Text = "---"
		task.wait(1)
		if invalid == false then
			ind.Text = "BUY"
		end
		debouncr = false
	end
end

local function remove_val(ind)
	info_dir.Text = ""
	image.Image = ""
	name_dir.Text = ""
	price_dir.Text = ""
	--later
end


green_butonz.Activated:Connect(function()
	if info_dir.Text ~= "" or image.Image ~= "" or name_dir.Text ~= "" or price_dir.Text ~= "" then
		if not player_crv.Backpack:FindFirstChild(name_dir.Text) then
			if player_crv.leaderstats.Scraps.Value >= tonumber(price_dir.Text) then
				remote_req:FireServer(name_dir.Text, price_dir.Text)
				if invalid == false and debouncr == false then
					green_butonz.Text = "BOUGHT!"
				end
				task.wait(2)
				if invalid == true or debouncr == true then
					green_butonz.Text = "???"
				else
					green_butonz.Text = "BUY"
				end
			else
				not_enough(green_butonz)
			end
		elseif player_crv.Backpack:FindFirstChild(name_dir.Text) then		
			owned_item(green_butonz)
		end
	end
end)

remote_req2.OnClientEvent:Connect(function()
	main_dir.Visible = true
end)

for ind, val in ipairs(main_dir.scroll_frame:GetChildren()) do
	local butonz_children
	if val:IsA("ImageButton") then
		butonz_children = val
		
		butonz_children.Activated:Connect(function()
			assign_data(butonz_children)
		end)
	end
end


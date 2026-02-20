-- npc_OOP: OOP constructor for spawning NPC models
-- Fixed: no longer overwrites Clone/rand_point on self each loop (Bug #5)
local npc_src = {}
npc_src.__index = npc_src

function npc_src.new(model: Model, spawn_point: Folder, requested_num: number, place_in: Folder)
	local npc_dir = {}
	setmetatable(npc_dir, npc_src)

	npc_dir.Model = model
	npc_dir.Clones = {}

	local points = spawn_point:GetChildren()

	for _ = 1, requested_num do
		local rand_point = points[math.random(1, #points)]
		local clone = model:Clone()
		clone.Parent = place_in

		if clone.PrimaryPart then
			clone:PivotTo(rand_point.CFrame)
		else
			local root = clone:FindFirstChild("HumanoidRootPart")
			if root then
				clone.PrimaryPart = root
				clone:PivotTo(rand_point.CFrame)
			else
				warn("[npc_OOP] Model '" .. model.Name .. "' has no PrimaryPart or HumanoidRootPart")
			end
		end

		table.insert(npc_dir.Clones, clone)
	end

	return npc_dir
end

return npc_src

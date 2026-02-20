local replicatclient = game:GetService("ReplicatedStorage")
local camera = workspace.CurrentCamera
local bulletspeed = 300

return function(OnShootEventData, Tool, Handle, Directions, FirePointObject, Misc)
	for dir, direct in pairs(Directions) do
		print(direct[1])
		local spawn_pos = FirePointObject and FirePointObject.WorldCFrame


		local velocity = Instance.new("BodyVelocity")
		local bullet = replicatclient.Miscs.Projectiles.Arrow:Clone()
		bullet.Parent = camera
		velocity.Velocity = Vector3.new(direct[1].X * bulletspeed, direct[1].Y * bulletspeed, direct[1].Z * bulletspeed)
		velocity.MaxForce = Vector3.new(math.huge,math.huge,math.huge)
		velocity.Parent = bullet
		bullet.Size = Vector3.new(0.5,0.5,1)
		bullet.CFrame = spawn_pos

	
	end
end

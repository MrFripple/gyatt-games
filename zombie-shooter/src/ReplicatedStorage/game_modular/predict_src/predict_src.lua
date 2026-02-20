local src = {}

function src:predict_player_pos(tar_pos: Vector3, tar_VEL: Vector3, projectileSpeed: Number, shooterPosition: Vector3, shooterVelocity: Vector3, gravity: Number)
	local distance = (tar_pos - shooterPosition).Magnitude

	local p = tar_pos - shooterPosition
	local v = tar_VEL - shooterVelocity
	local a = Vector3.new() -- Placeholder

	local timeTaken = (distance / projectileSpeed)

	if gravity > 0 then
		local timeTaken = projectileSpeed/gravity+math.sqrt(2*distance/gravity+projectileSpeed^2/gravity^2)
	end

	local goalX = tar_pos.X + v.X*timeTaken + 0.5 * a.X * timeTaken^2
	local goalY = tar_pos.Y + v.Y*timeTaken + 0.5 * a.Y * timeTaken^2
	local goalZ = tar_pos.Z + v.Z*timeTaken + 0.5 * a.Z * timeTaken^2

	return Vector3.new(goalX, goalY, goalZ)
end


return src

--Note: do not predict target with higher velocity than projectile's, or the same velocity as projectile's

local deg2Rad = (math.pi * 2) / 360 --https://docs.unity3d.com/ScriptReference/Mathf.Deg2Rad.html

local function getAngleBetweenTwoPoints(a, b)
    return math.acos(a:Dot(b) / (a.Magnitude * b.Magnitude))
end

--https://officialtwelve.blogspot.com/2015/08/projectile-interception.html
--[[return function(source, target, speed, sp, tp)
	local sourcePos = sp or (source.ClassName == "Attachment" and source.WorldPosition or source.Position)
	local targetPos = tp or (target.ClassName == "Attachment" and target.WorldPosition or target.Position)
	local targetVel = target.Velocity
	local relativePosition = (targetPos - sourcePos)
	local theta = getAngleBetweenTwoPoints(relativePosition, targetVel)
    --
	local a = (targetVel.Magnitude * targetVel.Magnitude) - (speed * speed)
	local b = -2 * math.cos(theta * deg2Rad) * relativePosition.Magnitude * targetVel.Magnitude
    local c = relativePosition.Magnitude * relativePosition.Magnitude
    local delta = math.sqrt((b * b) - (4 * a * c))
    local t = -(b + delta) / (2 * a)
    --
	local prediction = targetPos + (targetVel * t)
    local difference = (prediction - sourcePos)
    return difference.Unit
end]]

--https://devforum.roblox.com/t/making-a-lead-shot-indicator/325666/9
return function(source, target, speed, sp, tp)
	local predictedDir
	local sourcePos = sp or (source.ClassName == "Attachment" and source.WorldPosition or source.Position)
	local targetPos = tp or (target.ClassName == "Attachment" and target.WorldPosition or target.Position)
	local targetVel = target.Velocity
	local relativePosition = (targetPos - sourcePos)
    --
    local a = speed ^ 2 - targetVel:Dot(targetVel)
    local b = -2 * targetVel:Dot(relativePosition)
    local c = -relativePosition:Dot(relativePosition)
	local d = b ^ 2 - 4 * a * c
	if d < 0 then
		warn("Impossible to hit the moving target [Projectile velocity: "..speed.." studs/s - Target velocity: "..targetVel.Magnitude.." studs/s]")
		return nil
	else
		local t0 = (-b + math.sqrt(d)) / (2 * a)
		local t1 = (-b - math.sqrt(d)) / (2 * a)
		if ((t0 < 0) and (t1 < 0)) then
			warn("No solutions.")
			return nil
		elseif ((t0 > 0) and (t1 < 0)) then
			predictedDir = (relativePosition + targetVel * t0) / t0
			predictedDir = relativePosition / t0 + targetVel
		elseif ((t0 < 0) and (t1 > 0)) then
			predictedDir = (relativePosition + targetVel * t1) / t1
			predictedDir = relativePosition / t1 + targetVel
		elseif ((t0 > 0) and (t1 > 0)) then
			local rand = math.random(1, 2)
			local chosen = rand == 1 and t0 or t1
			predictedDir = (relativePosition + targetVel * chosen) / chosen
			predictedDir = relativePosition / chosen + targetVel
		end
	end
	--
	if predictedDir then
		return predictedDir.Unit
	else
		warn("Failed to predict direction because both projectile and target have the same velocity [Projectile velocity: "..speed.." studs/s - Target velocity: "..targetVel.Magnitude.." studs/s]")
		return nil
	end
end
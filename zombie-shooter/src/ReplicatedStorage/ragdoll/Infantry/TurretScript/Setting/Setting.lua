local Module = {
	--	====================
	--	BASIC
	--	A basic settings for the gun
	--	====================
	
	--Even if effect names are typos or not existing, no errors will be thrown. Same with "FireSound"
	MuzzleEffect = "MuzzleEffect";
	HitEffect = "HitEffect";
	BloodEffect = "BloodEffect";
	MetalEffect = "MetalEffect";
	BlockEffect = "BlockEffect";
	ExplosionEffect = "ExplosionEffect";
	GoreEffect = "GoreEffect";	
	
	FireSound = "FireSound";
	
	BaseDamage = 0.4;
	FireRate = 0.10; --In second
	Spread = 2; --In degree
	Ammo = 30; --Set to "math.huge" to make this turret have infinite ammo
	DamageMultipliers = { --You can add more body parts to modify damage
		["Head"] = 2,
	};

	ShootCounts = 0;

	--	====================
	--	LASER TRAIL
	--	Create a trail of laser when travelling
	--	====================	

	LaserTrailEnabled = false;
	LaserTrailWidth = 0.5;
	LaserTrailHeight = 0.5;
	LaserTrailColor = Color3.fromRGB(0, 170, 255);
	RandomizeLaserColorIn = "None"; --"Whole" or "Segment"? Set to "None" to not use this
	LaserColorCycleTime = 5; --Duration of time to go through rainbow (not random colors). NOTE: This setting only works when "LaserBeam" and "RandomizeLaserColorIn" are enabled
	LaserTrailMaterial = Enum.Material.Neon;
	LaserTrailShape = "Block"; --"Block", "Cylinder" or... "Cone"?
	LaserTrailReflectance = 0;
	LaserTrailTransparency = 0;
	LaserTrailVisibleTime = 1; --In second
	LaserTrailFadeTime = 0.5; --In second
	ScaleLaserTrail = false; --Scale time is influenced by "LaserTrailFadeTime"
	LaserTrailScaleMultiplier = 1.5;

	--	====================
	--	LIGHTNING BOLT
	--	Create a trail of lightning when travelling
	--	====================		

	LightningBoltEnabled = false;
	BoltCount = 1;
	BoltRadius = 5;
	BoltWideness = 5;
	BoltWidth = 0.5;
	BoltHeight = 0.5;
	BoltColor = Color3.fromRGB(0, 170, 255);
	RandomizeBoltColorIn = "None"; --"Whole" or "Segment"? Set to "None" to not use this
	BoltMaterial = Enum.Material.Neon;
	BoltShape = "Block"; --"Block", "Cylinder" or... "Cone"?
	BoltReflectance = 0;
	BoltTransparency = 0;
	BoltVisibleTime = 1; --In second
	BoltFadeTime = 0.5; --In second
	ScaleBolt = false; --Scale time is influenced by "BoltFadeTime"
	BoltScaleMultiplier = 1.5;	

	--	====================
	--	GORE VISUALIZER
	--	Create gore effect when humanoid died
	--	====================

	GoreEffectEnabled = false;
	GoreSoundIDs = {1930359546};
	GoreSoundPitchMin = 1; --Minimum pitch factor you will acquire
	GoreSoundPitchMax = 1.5; --Maximum pitch factor you will acquire
	GoreSoundVolume = 1;
	FullyGibbedLimbChance = 50; --In percent

	--  ====================
	--  DAMAGE DROPOFF
	--  Calculate how the damage of a single shot decreases when the target hit is at a distance away from the gun shot. NOTE: This setting won't apply with "ExplosiveEnabled"
	--  ====================

	DamageDropOffEnabled = false;
	ZeroDamageDistance = 10000; --Anything hit at or beyond this distance will receive no damage; default is 10000
	FullDamageDistance = 1000; --Maximum distance that shots will do full damage. Default is 1000 and anything hit beyond this distance will receive less and less damage as the distance nears "ZeroDamageDistance"

	--	====================
	--	CRITICAL DAMAGE
	--	Damage critically within its chance
	--	====================

	CriticalDamageEnabled = false;
	CriticalBaseChance = 5; --In percent
	CriticalDamageMultiplier = 3;

	--	====================
	--	HIT VISUALIZER
	--	Create hit effect when a bullet hit something but not character(And hit sound, too)
	--	====================

	HitEffectEnabled = true;
	HitSoundIDs = {14634287239, 14634287526};
	HitSoundPitchMin = 0.9; --Minimum pitch factor you will acquire
	HitSoundPitchMax = 1.2; --Maximum pitch factor you will acquire
	HitSoundVolume = 0.5;
	CustomHitEffect = true; --Emits your custom hit effect. NOTE: If you this setting disabled, hit effect will set to default(material tracker included)
	NormalizeHitEffect = true;
	
	BulletHoleEnabled = false;
	BulletHoleSize = 0.5;
	BulletHoleTexture = {2078626}; --You can insert more IDs
	BulletHoleVisibleTime = 3; --In second
	BulletHoleFadeTime = 1; --In second
	PartColor = true; --Set to hit object color

	--How to add custom sounds for any material	

	--Go to ReplicatedStorage -> Miscs -> GunVisualEffects -> Common (Folder with specific tool name if you don't use common effects)
	-->>>
	--Open "HitEffect" folder and choose one of material folders
	-->>>
	--Add a "MaterialSounds" folder into it and insert any sound you desire
	-->>>
	--To play sound with different volume and pitch, add a folder named "Volume" or "Pitch" into specific sound object. Then insert two "Min" and "Max" number values into that folder, and adjust them whatever you like

	--How to add custom decals for bullet hole	

	--Do the same thing as first two steps of the way adding custom sound
	-->>>
	--Add a "MaterialDecals" folder into it and insert int value which defines id of decal. Don't forget to add "PartColor" bool value into value object, and keep it disabled if you don't want decal's color to be blended into hit part's

	--	====================
	--	BLOOD VISUALIZER
	--	Create blood when a bullet hit character(And hit character sound, too)
	--	====================
	
	--Blood
	BloodEnabled = true;
	HitCharSndIDs = {14634287239, 14634287526};
	HitCharSndPitchMin = 1; --Minimum pitch factor you will acquire
	HitCharSndPitchMax = 1; --Maximum pitch factor you will acquire
	HitCharSndVolume = 0.2;
	NormalizeBlood = false;

	BloodWoundEnabled = false;
	BloodWoundSize = 0.5;
	BloodWoundTexture = {2078626}; --You can insert more IDs
	BloodWoundTextureColor = Color3.fromRGB(255, 0, 0);
	BloodWoundVisibleTime = 3; --In second
	BloodWoundFadeTime = 1; --In second
	BloodWoundPartColor = true; --Set to hit object color
	
	--Metal
	MetalEnabled = true; --Enable the bullet to create metal effect upon hitting character. NOTE: Must tag character "IAmMetal" in order to make it work
	HitMetalSndIDs = {5462109045, 5462111332, 5462112925, 5462114029};
	HitMetalSndPitchMin = 1; --Minimum pitch factor you will acquire
	HitMetalSndPitchMax = 1; --Maximum pitch factor you will acquire
	HitMetalSndVolume = 1;
	
	MetalHoleEnabled = true;
	MetalHoleSize = 0.5;
	MetalHoleTexture = {2078626}; --You can insert more IDs
	MetalHoleTextureColor = Color3.fromRGB(255, 0, 0);
	MetalHoleVisibleTime = 3; --In second
	MetalHoleFadeTime = 1; --In second
	MetalHolePartColor = true; --Set to hit object color	

	--	====================
	--	BULLET WHIZZING SOUND
	--	Create a sound when a bullet travelling through character
	--	====================

	WhizSoundEnabled = false;
	WhizSoundIDs = {3809084884, 3809085250, 3809085650, 3809085996, 3809086455};
	WhizSoundVolume = 1;
	WhizSoundPitchMin = 1; --Minimum pitch factor you will acquire
	WhizSoundPitchMax = 1; --Maximum pitch factor you will acquire
	WhizDistance = 25;

	--	====================
	--	MUZZLE
	--	Create a muzzle flash when firing
	--	====================

	MuzzleFlashEnabled = false;
	MuzzleLightEnabled = false;
	LightBrightness = 4;
	LightColor = Color3.new(255/255, 283/255, 0/255);
	LightRange = 15;
	LightShadows = true;
	VisibleTime = 0.01; --In second

	--	====================
	--	SHOTGUN
	--	Enable the gun to fire multiple bullet in one shot
	--	====================

	ShotgunEnabled = false;
	BulletPerShot = 8;

	ShotgunPattern = false;
	SpreadPattern = { --{x, y}. The number of tables inside it should be the same as "BulletPerShot"
		-- inner 3
		{0, -0.4};
		{-0.35, 0.2};
		{0.35, 0.2};

		-- outer five
		{0, 1};
		{0.95, 0.31};
		{0.59, -0.81};
		{-0.59, -0.81};
		{-0.95, 0.31};
	};

	--	====================
	--	BURST FIRE
	--	Enable the gun to do burst firing like Assault Rifle
	--	====================

	BurstFireEnabled = false;
	BulletPerBurst = 3;
	BurstRate = 0.075; --In second

	--	====================
	--	EXPLOSIVE
	--	Make a bullet explosive so user can deal a damage to multiple enemy in single shot. NOTE: Explosion won't break joints
	--	====================

	ExplosiveEnabled = false;
	ExplosionSoundEnabled = true;
	ExplosionSoundIDs = {163064102};
	ExplosionSoundVolume = 1;
	ExplosionSoundPitchMin = 1; --Minimum pitch factor you will acquire
	ExplosionSoundPitchMax = 1.5; --Maximum pitch factor you will acquire
	ExplosionRadius = 8;

	DamageBasedOnDistance = false;
	DamageThroughWall = true;

	SelfDamage = false;
	SelfDamageRedution = 0.5; --In percent
	ReduceSelfDamageOnAirOnly = false;

	CustomExplosion = false;

	ExplosionKnockback = false; --Enable the explosion to knockback player. Useful for rocket jumping
	ExplosionKnockbackPower = 50;
	ExplosionKnockbackMultiplierOnPlayer = 2;
	ExplosionKnockbackMultiplierOnTarget = 2;

	ExplosionCraterEnabled = true;
	ExplosionCraterSize = 3;
	ExplosionCraterTexture = {53875997}; --You can insert more IDs
	ExplosionCraterVisibleTime = 3; --In second
	ExplosionCraterFadeTime = 1; --In second
	ExplosionCraterPartColor = false; --Set to hit object color

	--	====================
	--	PROJECTILE VISUALIZER
	--	Display a travelling projectile
	--	====================

	ProjectileType = "None"; --Set to "None" to not to visualize projectile
	BulletSpeed = 2900;
	TravelType = "Distance"; --Switch to either "Distance" or "Lifetime" to change how the bullet travels
	Range = 5000; --The furthest distance the bullet can travel
	Lifetime = 5; --The longest time the bullet can travel
	Acceleration = Vector3.new(0, 0, 0);
	RealAcceleration = 0;
	InvertRealAcceleration = false; --Set to true to make "BulletSpeed" fade out, and vice versa
	InitialBulletSpeed = 0; --Only works when "RealAcceleration" is over 0 and "InvertRealAcceleration" is not set to true	

	BulletParticle = true;
	BulletType = "Normal";
	MotionBlur = true;
	BulletSize = 0.4;
	BulletBloom = 0.005;
	BulletBrightness = 400;

	CanSpinPart = false;
	SpinX = 3;
	SpinY = 0;
	SpinZ = 0;

	DebrisProjectile = false; --Enable the projectile to become debris after hit
	AnchorDebris = false;
	CollideDebris = true;
	NormalizeDebris = false;
	BounceDebris = true; --Disable "AnchorDebris" first
	BounceVelocity = 30;
	WeldDebris = false; --Disable "AnchorDebris" and "CollideDebris" first

	DecayProjectile = false; --Enable the projectile to become debris when it stops travelling
	AnchorDecay = false;
	CollideDecay = true;
	DecayVelocity = 30;
	VelocityInfluence = true; --Apply previous velocity of travelling projectile to decaying one's, instead of "DecayVelocity"

	DisableDebrisContents = {  --Disable projectile's contents when it becomes debris
		Light = false;
		Particle = false;
		Trail = false;
		Beam = false;
		Sound = false;
	};

	Homing = false; --Allow projectile to move towards target
	HomingDistance = 250;
	TurnRatePerSecond = 1;
	HomeThroughWall = false;
	LockOnOnHovering = false;
	
	BlockBullet = true; --Enable the bullet to be blocked upon hitting. NOTE: Must tag model "CanBlock" (any value-type object with that name) in order to make it work
	BlockEffectEnabled = true;
	BlockSoundIDs = {13583794181};
	BlockSoundPitchMin = 1; --Minimum pitch factor you will acquire
	BlockSoundPitchMax = 1; --Maximum pitch factor you will acquire
	BlockSoundVolume = 1;
	NormalizeBlockEffect = true;
	ReflectBullet = false; --Enable the bullet to be reflected after getting blocked. NOTE: If model has	"CanBlock" tag, add "CanReflect" (any value-type object with that name) into it in order to make this setting work
	
	--To make bullet ignore CanBlock-tagged model, add "TEAM" (BrickColor value) into "CanBlock". The bullet will ignore it based on team colors (like Roblox's team system). NOTE: Your character must have "TEAM" tag to make this work
	
	RaycastHitbox = false; --Expand raycast. Useful for a projectile with bigger size and unique shape. NOTE: Experimental and very expensive, use it wisely
	RaycastHitboxData = { --Ray point data for raycast hitbox. Use CFrame only as it does same thing as Vector3, but also respects object space
		CFrame.new(-1, 1, -1);
		CFrame.new(1, 1, -1);
		CFrame.new(-1, -1, -1);
		CFrame.new(1, -1, -1);
		CFrame.new(1, -1, 1);
		CFrame.new(-1, -1, 1);
		CFrame.new(-1, 1, 1);
		CFrame.new(1, 1, 1);
	};
	
	--To make raycast hitbox data easily, add an attachment to projectile (create a new part if projectile doesn't exist), position it and then copy and paste its position to "RaycastHitboxData" table (CFrame.new(AttachmentPosition)). And repeat

	ShapeCast = false; --Use Roblox's official shapecast. NOTE: Enabling this will disable "RaycastHitbox" setting
	CastShape = "Block"; --"Block" or "Sphere"?
	CastSize = Vector3.new(1, 1, 1); --For "Block" shape
	CastRadius = 5; --For "Sphere" shape

	AnchorPoint = CFrame.new(0, 0, 0); --Specific point to align with ray point. NOTE: This only works when "BounceAmount" value is above 0 or "SuperBounce" is enabled
	BounceDelay = 1; --Duration of ignoring last hit object. Useful for avoiding unexpected behaviour when projectile's hitbox point overlaps object that was hit previously. For "RaycastHitbox" and "ShapeCast" only

	UpdateRayInExtra = false; --Additional update for your custom raycast behavior, such as sine wave projectile
	ExtraRayUpdater = "Template"; --Name of updater, see "ReplicatedStorage" -> "Modules" -> "RayUpdateFolder"

	ShootType = "Projectile";
	CustomShotName = "Template"; --For "Custom" shoot type only
	CustomShotData = {};

	--Projectile: Shoot bullet with physic-based arc
	--Hitscan: Shoot bullet with light-speed
	--Custom: Shoot fully customizable bullet that doesn't rely on gun settings. NOTE: For server only

	--NOTE: Setting "ShootType" "Hitscan" will restrict the following physic-based settings:
	--"Acceleration"
	--"Homing"
	--"RaycastHitbox"
	--Ricochet effect ("BounceElasticity", "FrictionConstant", "IgnoreSlope", "SuperBounce", "HitEventOnTermination") [Ricochet effect still works for hitscan however. But only physic-based settings are disabled]

	--	====================
	--	CHARGED SHOT
	--	Make a gun charging before firing. Useful for a gun like "Railgun" or "Laser Cannon"
	--	====================

	ChargedShotEnabled = false;
	ChargingTime = 1;

	--	====================
	--	MISCELLANEOUS
	--	Etc. settings for the gun
	--	====================

	Knockback = 0; --Setting above 0 will enabling the gun to push enemy back
	Lifesteal = 0; --In percent - Setting above 0 will allow user to steal enemy's health by dealing a damage to them

	Debuff = false; --Enable the bullet to give enemy a debuff. Source of debuff can be found inside "ReplicatedStorage" -> "Miscs" -> "Debuffs"
	DebuffName = "";
	DebuffChance = 100;
	ApplyDebuffOnCritical = false; --Enable "CriticalDamageEnabled" first

	PenetrationType = "HumanoidPenetration"; --2 types: "WallPenetration" and "HumanoidPenetration"
	PenetrationDepth = 0; --"WallPenetration" only. This is how many studs a bullet can penetrate into a wall. So if penetration is 0.5 and the wall is 1 studs thick, the bullet won't come out the other side. NOTE: "ExplosiveEnabled" doesn't apply to this, and having "RaycastHitbox" enabled can take more studs at a time when penetrating solid objects 
	PenetrationAmount = 0; --"HumanoidPenetration" only. Setting above 0 will enabling the gun to penetrate up to XX victim(s). Cannot penetrate wall. NOTE: "ExplosiveEnabled" doesn't apply to this
	PenetrationIgnoreDelay = math.huge; --Time before removing penetrated objects from ignore list. Useful for when you have "Homing" enabled. Set to "math.huge" to prevent from removing
	PenetrationModifiers = {
		--["Plastic"] = 1;
	}; --"WallPenetration" only. Allow to modify "PenetrationDepth" reduction based on material of hit part. The value range for each listed material is 0-1 (Default is 1), and lowering the value makes reduction more potent
	
	BounceAmount = 0; --Setting above 0 will enabling the bullet to bounce objects in amount of bounces. NOTE: This will disable "PenetrationDepth" setting but "PenetrationAmount", and having "RaycastHitbox" enabled will sometimes make the bullet bounce weirdly
	BounceElasticity = 1;
	FrictionConstant = 0;
	IgnoreSlope = false; -- Enable the bullet to keep bouncing forwards on slope. Useful for a Metal Slug's Drop Shot styled projectile. NOTE: This only works when "Acceleration" is not a zero vector, and its Y axis is lower than 0
	SlopeAngle = 45; -- Angle of slope to stop bouncing forwards
	BounceHeight = 50;
	NoExplosionWhileBouncing = false; --Enable the bullet to be prevented from exploding on bounce. NOTE: "NoExplosionWhileBouncing" will be disabled after reaching 0 bounce
	StopBouncingOn = "None"; --Enable the bullet to be forced to stop bouncing after hitting "Humanoid" or "Object". Set to "None" to disable this
	SuperBounce = false; --Enable the bullet to bounce indefinitely. NOTE: This doesn't affect "BounceAmount" but won't remove bullet regardless of its limited amount of bounces
	BounceBetweenHumanoids = false; --Enable the bullet to reflect on other humanoids. NOTE: This has shared settings with "Homing" like "HomingDistance" and "HomeThroughWall" (No need to enable "Homing" however)
	PredictDirection = false; --Predict humanoid's movement to bounce at. NOTE: This does not apply to "HitscanMode"
	MaxBounceAngle = 0; --The maximum angle for a bounce. Value range is 0-90, and lowering the value will make bullet become likely to be bounced and vice versa
	UsePartDensity = false; --Affects bounce angle
	UseBulletSpeed = false; --Affects bounce angle
	
	HitEventOnTermination = true; --Trigger "FinalHit" event after exceeding maximum lifetime or travel distance. Useful for a TF2 styled grenade launcher

	FriendlyFire = false; --Enable the user to inflict damage on teammates (works with custom "TEAM" as well)

	BlacklistParts = {["Part Name Here"] = true}; --Put any part name you want here to blacklist
	IgnoreBlacklistedParts = true; --Enable the bullet to go through blacklisted parts. Set to false to make bullet hit at them (won't detect humanoid at that moment) 	

	CanBreakGlass = true;

	OnHitEventName = "None";
	OnHitEventData = {};	
	
	OnShootEventName = "None";
	OnShootEventData = {};
	
	--	====================
	--	CONDITIONABLE MODS
	--	Mod settings under special conditions
	--	====================

	Conditions = {
		--[[
		["Maxwell"] = {
			Settings = {
				Auto = true;
				FireRate = 0.1;
			}; --Set values from existing settings
			Mods = {
				BaseDamage = 1.5;
			}; --Multiplies values of existing settings. NOTE: Must be number
			Adds = {
				NewValue = true;
			}; --Add new settings
		};
		]]
	}; --Affect shot generally
	ConditionsInIndividualShot = {}; --Affect shot from burst fire
	ConditionsInIndividualBullet = {}; --Affect individual bullet (shotgun)	

	--	====================
	--	END OF SETTING
	--	====================
}

return table.isfrozen(Module) and Module or table.freeze(Module)
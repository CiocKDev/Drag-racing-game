--!strict
-- Gli effetti di un'auto in corsa: sbuffi, fiammate, fumo, scintille, ingranaggi, scie e sgommate. Si creano una
-- volta sola insieme all'auto e poi si riaccendono: a un click non nasce niente di nuovo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarMotion = require(ReplicatedStorage.Shared.CarMotion)
local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local Types = require(ReplicatedStorage.Shared.Types)

local TEXTURES = "rbxasset://textures/particles/"
local WHITE = Color3.new(1, 1, 1)

-- Sbuffi al secondo di ogni scarico, dal motore al minimo a quello carico.
local MIN_PUFF_RATE = 7 -- provvisorio
local MAX_PUFF_RATE = 30 -- provvisorio

local BLUE_FLAME = ColorSequence.new(Color3.fromRGB(60, 150, 255), Color3.fromRGB(20, 50, 255))
local ORANGE_FLAME = ColorSequence.new(Color3.fromRGB(255, 225, 110), Color3.fromRGB(255, 70, 20))
local FLAME_STUDS = 2.6 -- provvisorio
local FLAME_COUNT = 14 -- provvisorio
local GOOD_LAUNCH_FLAME_SCALE = 0.8 -- provvisorio
local PERFECT_LAUNCH_FLAME_SCALE = 1.6 -- provvisorio

-- Le fiamme continue delle scene fortunate, dagli scarichi.
local LUCK_FLAME_STUDS = 5.5 -- provvisorio
local LUCK_LIGHT_BRIGHTNESS = 1.6 -- provvisorio
local FIRE_LIGHT_COLOR = Color3.fromRGB(255, 140, 40)
local NITRO_LIGHT_COLOR = Color3.fromRGB(70, 150, 255)
local PORTAL_LIGHT_COLOR = Color3.fromRGB(170, 80, 255)

local LAUNCH_SMOKE_COUNTS: { [Types.ClickQuality]: number } = {
	Miss = 3, -- provvisorio
	Good = 9, -- provvisorio
	Perfect = 24, -- provvisorio
}
local SPARK_COUNT = 26 -- provvisorio

-- Il lampo illumina l'auto e l'asfalto, mai tutto lo schermo.
local FLASH_SECONDS = 0.35 -- provvisorio
local FLASH_BRIGHTNESS = 9 -- provvisorio
local FLASH_RANGE = 26 -- provvisorio

local BURNED_SMOKE_SECONDS = 1.7 -- provvisorio

local GEAR_DIAMETER = 1.5 -- provvisorio
local GEAR_THICKNESS = 0.4
local GEAR_COLOR = Color3.fromRGB(190, 195, 205)
local GEAR_HOLE_COLOR = Color3.fromRGB(45, 45, 50)

-- La durata è fissa: più l'auto è veloce, più la scia è lunga.
local TRAIL_SECONDS = 0.6 -- provvisorio
-- Le linee nascono poco dentro il modello, strette, e si allargano uscendo: sembrano attaccate all'auto.
local TRAIL_TUCK_STUDS = 0.7 -- provvisorio
-- Gli scarichi stanno in basso: la linea parte più avanti, così la nasconde il paraurti.
local EXHAUST_TRAIL_TUCK_STUDS = 2.5 -- provvisorio
local TRAIL_WIDTH_SCALE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.3),
	NumberSequenceKeypoint.new(0.05, 1),
	NumberSequenceKeypoint.new(1, 0),
})
-- Quelle degli scarichi sono più sottili di quelle dei fanali.
local EXHAUST_TRAIL_SHARE = 0.6 -- provvisorio
-- Sotto questa velocità, in metri al secondo, la scia di fuoco si spegne.
local FIRE_MIN_SPEED = 10 -- provvisorio

-- Ogni linea ha un colore solo, che cambia: lungo la scia non si vedrebbe, perché dietro l'auto ne entra
-- nello schermo appena l'inizio.
local RAINBOW_TURNS_PER_SECOND = 0.6 -- provvisorio
local FIRE_TRAIL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 215, 70)),
	ColorSequenceKeypoint.new(0.12, Color3.fromRGB(255, 120, 25)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 40, 20)),
})

-- Sgommata: due strisce nere sull'asfalto, una per ruota posteriore, e il fumo delle gomme.
local SKID_SECONDS = 4 -- provvisorio
local SKID_WIDTH = 0.9 -- provvisorio
-- Appena sopra l'asfalto, altrimenti sfarfallano.
local SKID_HEIGHT = 0.12
local SKID_COLOR = Color3.fromRGB(18, 18, 20)
local SKID_SMOKE_RATE = 22 -- provvisorio

type CarTrail = {
	trail: Trail,
	top: Attachment,
	bottom: Attachment,
	-- Il centro della linea.
	origin: CFrame,
	-- true se esce dallo scarico: si vede dal secondo gradino in poi. L'altra esce dal fanale.
	isExhaust: boolean,
}

export type Effects = {
	car: Model,
	trailColor: Color3,
	puffs: { ParticleEmitter },
	flames: { ParticleEmitter },
	launchSmokes: { ParticleEmitter },
	fires: { ParticleEmitter },
	luckFlames: { ParticleEmitter },
	-- La luce fissa di una scena fortunata; nil se non c'è.
	luckLight: Color3?,
	shockWave: ParticleEmitter,
	sparks: ParticleEmitter,
	hoodSmoke: ParticleEmitter,
	flash: PointLight,
	flashSeconds: number,
	gears: { Model },
	gearSeconds: number,
	skids: { Trail },
	trails: { CarTrail },
	trailStage: number,
	rainbowTurns: number,
}

local CarEffects = {}

-- L'auto è ancora con il pivot all'origine: position è nel suo verso. Le particelle escono lungo l'asse
-- Y del punto: backDegrees 0 è in alto, 90 all'indietro.
local function createPoint(
	root: BasePart,
	name: string,
	position: Vector3,
	backDegrees: number
): Attachment
	local point = Instance.new("Attachment")
	point.Name = name
	point.CFrame =
		root.CFrame:ToObjectSpace(CFrame.new(position) * CFrame.Angles(math.rad(backDegrees), 0, 0))
	point.Parent = root
	return point
end

local function createEmitter(parent: Instance, name: string, texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = TEXTURES .. texture
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = parent
	return emitter
end

local function createSmoke(parent: Instance, name: string, color: Color3): ParticleEmitter
	local smoke = createEmitter(parent, name, "smoke_main.dds")
	smoke.Color = ColorSequence.new(color)
	smoke.Transparency = NumberSequence.new(0.25, 1)
	smoke.RotSpeed = NumberRange.new(-60, 60)
	return smoke
end

-- Il fuoco viaggia con l'auto: lasciato sulla strada, a questa velocità non si vedrebbe.
local function createFire(parent: Instance, name: string): ParticleEmitter
	local fire = createEmitter(parent, name, "fire_main.dds")
	fire.LockedToPart = true
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Transparency = NumberSequence.new(0.1, 1)
	fire.SpreadAngle = Vector2.new(9, 9)
	return fire
end

-- Una fiamma nasce stretta come lo scarico, si gonfia e si spegne.
local function getFlameSize(studs: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.4, studs),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local function createGearPart(gear: Model, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Parent = gear
	return part
end

-- Un ingranaggio da cartone animato, con l'asse su X: disco, sei denti e foro scuro.
local function createGear(): Model
	local gear = Instance.new("Model")
	gear.Name = "FlyingGear"
	gear.PrimaryPart = createGearPart(
		gear,
		Enum.PartType.Cylinder,
		Vector3.new(GEAR_THICKNESS, GEAR_DIAMETER, GEAR_DIAMETER),
		GEAR_COLOR
	)
	local toothSize = Vector3.new(GEAR_THICKNESS, GEAR_DIAMETER * 1.35, GEAR_DIAMETER * 0.26)
	for index = 0, 2 do
		local teeth = createGearPart(gear, Enum.PartType.Block, toothSize, GEAR_COLOR)
		teeth.CFrame = CFrame.Angles(math.rad(index * 60), 0, 0)
	end
	local holeDiameter = GEAR_DIAMETER * 0.4
	createGearPart(
		gear,
		Enum.PartType.Cylinder,
		Vector3.new(GEAR_THICKNESS + 0.06, holeDiameter, holeDiameter),
		GEAR_HOLE_COLOR
	)
	return gear
end

local function createTrail(root: BasePart, position: Vector3, isExhaust: boolean): CarTrail
	local tuckStuds = if isExhaust then EXHAUST_TRAIL_TUCK_STUDS else TRAIL_TUCK_STUDS
	local start = position - Vector3.new(0, 0, tuckStuds)
	local top = createPoint(root, "TrailTop", start, 0)
	local bottom = createPoint(root, "TrailBottom", start, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = TRAIL_WIDTH_SCALE
	trail.Lifetime = TRAIL_SECONDS
	trail.FaceCamera = true
	trail.LightEmission = 0.6
	trail.LightInfluence = 0
	trail.Parent = root
	return {
		trail = trail,
		top = top,
		bottom = bottom,
		origin = top.CFrame,
		isExhaust = isExhaust,
	}
end

-- Piatta sull'asfalto, sotto una ruota posteriore.
local function createSkid(root: BasePart, wheelPosition: Vector3): Trail
	local ground = Vector3.new(wheelPosition.X, SKID_HEIGHT, wheelPosition.Z)
	local halfWidth = Vector3.new(SKID_WIDTH / 2, 0, 0)
	local skid = Instance.new("Trail")
	skid.Name = "Skid"
	skid.Attachment0 = createPoint(root, "SkidLeft", ground - halfWidth, 0)
	skid.Attachment1 = createPoint(root, "SkidRight", ground + halfWidth, 0)
	skid.Color = ColorSequence.new(SKID_COLOR)
	skid.Transparency = NumberSequence.new(0.25, 1)
	skid.Lifetime = SKID_SECONDS
	skid.Enabled = false
	skid.Parent = root
	return skid
end

local function applyTrailStage(effects: Effects)
	local stage = FeedbackConfig.TRAIL_STAGES[effects.trailStage]
	for _, carTrail in effects.trails do
		-- Nella scia di fuoco i fanali tengono il colore dell'auto: resta riconoscibile.
		carTrail.trail.Color = if stage.look == "Flame" and carTrail.isExhaust
			then FIRE_TRAIL
			else ColorSequence.new(effects.trailColor)
		carTrail.trail.Enabled = not carTrail.isExhaust or stage.look ~= "Line"
		local width = stage.widthStuds * (if carTrail.isExhaust then EXHAUST_TRAIL_SHARE else 1)
		carTrail.top.CFrame = carTrail.origin * CFrame.new(0, width / 2, 0)
		carTrail.bottom.CFrame = carTrail.origin * CFrame.new(0, -width / 2, 0)
	end
end

local function updateRainbow(effects: Effects, frameSeconds: number)
	effects.rainbowTurns += frameSeconds * RAINBOW_TURNS_PER_SECOND
	for index, carTrail in effects.trails do
		local hue = (effects.rainbowTurns + index / #effects.trails) % 1
		carTrail.trail.Color = ColorSequence.new(Color3.fromHSV(hue, 0.8, 1))
	end
end

-- Dove sta un punto del modello, rispetto all'auto; fallback se il modello non ce l'ha.
local function findPosition(car: Model, name: string, fallback: Vector3): Vector3
	local point = car:FindFirstChild(name, true)
	return if point and point:IsA("Attachment") then point.WorldPosition else fallback
end

-- Prepara tutti gli effetti, spenti. L'auto deve avere il pivot all'origine. Vanno tolti con
-- CarEffects.destroy.
function CarEffects.create(car: Model, carData: Types.CarData): Effects
	local root = car.PrimaryPart :: BasePart
	local trailColor = Color3.fromHex(carData.trailHex)
	local halfWidth, halfLength = root.Size.X / 2, root.Size.Z / 2

	local groundPoint = createPoint(root, "GroundEffects", Vector3.new(0, 0.3, 0), 0)
	local shockWave = createEmitter(groundPoint, "ShockWave", "explosion01_shockwave_main.dds")
	-- Piatta sull'asfalto: per questo serve una velocità, anche minima, verso l'alto.
	shockWave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	shockWave.Speed = NumberRange.new(0.01)
	shockWave.Lifetime = NumberRange.new(0.55)
	shockWave.Size = NumberSequence.new(4, 34)
	shockWave.Transparency = NumberSequence.new(0.1, 1)
	shockWave.Color = ColorSequence.new(WHITE, trailColor)
	shockWave.LightEmission = 1
	shockWave.LightInfluence = 0

	local tailPoint = createPoint(root, "TailEffects", Vector3.new(0, 0.6, halfLength), 60)
	local sparks = createEmitter(tailPoint, "Sparks", "sparkles_main.dds")
	sparks.LockedToPart = true
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 120, 20))
	sparks.Size = NumberSequence.new(0.9, 0.1)
	sparks.Lifetime = NumberRange.new(0.3, 0.7)
	sparks.Speed = NumberRange.new(12, 26)
	sparks.SpreadAngle = Vector2.new(75, 40)
	sparks.Acceleration = Vector3.new(0, -40, 0)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0

	local flash = Instance.new("PointLight")
	flash.Name = "Flash"
	flash.Range = FLASH_RANGE
	flash.Enabled = false
	flash.Parent = createPoint(root, "FlashPoint", Vector3.new(0, 3, halfLength + 2), 0)

	local hoodPosition = Vector3.new(0, root.Position.Y + root.Size.Y / 2, -halfLength + 1.5)
	local hoodSmoke = createSmoke(
		createPoint(root, "HoodEffects", hoodPosition, 0),
		"HoodSmoke",
		Color3.fromRGB(28, 28, 28)
	)
	hoodSmoke.Size = NumberSequence.new(2.5, 10)
	hoodSmoke.Lifetime = NumberRange.new(0.7, 1.3)
	hoodSmoke.Speed = NumberRange.new(9, 15)
	hoodSmoke.SpreadAngle = Vector2.new(22, 22)
	hoodSmoke.Rate = 38

	local effects: Effects = {
		car = car,
		trailColor = trailColor,
		puffs = {},
		flames = {},
		launchSmokes = {},
		fires = {},
		luckFlames = {},
		luckLight = nil,
		shockWave = shockWave,
		sparks = sparks,
		hoodSmoke = hoodSmoke,
		flash = flash,
		flashSeconds = math.huge,
		gears = {},
		gearSeconds = math.huge,
		skids = {},
		trails = {},
		trailStage = 1,
		rainbowTurns = 0,
	}

	for side, sideName in { [-1] = "Left", [1] = "Right" } do
		local exhaustPosition = findPosition(
			car,
			"Exhaust" .. sideName,
			Vector3.new(side * halfWidth / 2, 1, halfLength)
		)
		local exhaust = createPoint(root, "ExhaustEffects", exhaustPosition, 80)
		local puff = createSmoke(exhaust, "Puff", Color3.fromRGB(205, 205, 210))
		puff.Size = NumberSequence.new(0.6, 2.8)
		puff.Lifetime = NumberRange.new(0.4, 0.8)
		puff.Speed = NumberRange.new(5, 9)
		puff.SpreadAngle = Vector2.new(14, 14)
		table.insert(effects.puffs, puff)
		local flame = createFire(exhaust, "Flame")
		flame.Lifetime = NumberRange.new(0.16, 0.38)
		table.insert(effects.flames, flame)

		local wheelPosition = Vector3.new(side * halfWidth, 0.6, halfLength * 0.7)
		local launchSmoke = createSmoke(
			createPoint(root, "WheelEffects", wheelPosition, 55),
			"LaunchSmoke",
			trailColor:Lerp(WHITE, 0.25)
		)
		launchSmoke.Size = NumberSequence.new(2, 9)
		launchSmoke.Lifetime = NumberRange.new(0.6, 1.2)
		launchSmoke.Speed = NumberRange.new(6, 16)
		launchSmoke.SpreadAngle = Vector2.new(35, 35)
		launchSmoke.LightInfluence = 0.3
		launchSmoke.Rate = SKID_SMOKE_RATE
		table.insert(effects.launchSmokes, launchSmoke)
		local wheel = car:FindFirstChild(if side < 0 then "WheelRL" else "WheelRR") :: BasePart
		table.insert(effects.skids, createSkid(root, wheel.Position))

		local trailPosition = findPosition(
			car,
			"Trail" .. sideName,
			Vector3.new(side * halfWidth * 0.8, root.Position.Y, halfLength)
		)
		local fire = createFire(exhaust, "Fire")
		fire.Color = ORANGE_FLAME
		fire.Size = getFlameSize(1.7)
		fire.Lifetime = NumberRange.new(0.15, 0.4)
		fire.Speed = NumberRange.new(12, 24)
		fire.Rate = 32
		table.insert(effects.fires, fire)
		local luckFlame = createFire(exhaust, "LuckFlame")
		luckFlame.Size = getFlameSize(LUCK_FLAME_STUDS)
		luckFlame.Lifetime = NumberRange.new(0.2, 0.5)
		luckFlame.Speed = NumberRange.new(20, 38)
		luckFlame.Rate = 60
		table.insert(effects.luckFlames, luckFlame)

		table.insert(effects.trails, createTrail(root, trailPosition, false))
		table.insert(effects.trails, createTrail(root, exhaustPosition, true))
	end
	for index = 1, CarMotion.GEAR_COUNT do
		effects.gears[index] = createGear()
	end
	applyTrailStage(effects)
	return effects
end

function CarEffects.destroy(effects: Effects)
	-- Quelli nascosti non sono dentro l'auto.
	for _, gear in effects.gears do
		gear:Destroy()
	end
end

-- Gli scarichi sbuffano finché l'auto aspetta il verde; load va da 0 a 1.
function CarEffects.setIdle(effects: Effects, isIdling: boolean, load: number)
	for _, puff in effects.puffs do
		puff.Enabled = isIdling
		puff.Rate = MIN_PUFF_RATE + (MAX_PUFF_RATE - MIN_PUFF_RATE) * load
	end
end

local function emitFlames(effects: Effects, scale: number, color: ColorSequence)
	for _, flame in effects.flames do
		flame.Color = color
		flame.Size = getFlameSize(FLAME_STUDS * scale)
		flame.Speed = NumberRange.new(10 * scale, 26 * scale)
		flame:Emit(math.ceil(FLAME_COUNT * math.max(scale, 0.6)))
	end
end

local function playFlash(effects: Effects, color: Color3)
	effects.flash.Color = color
	effects.flashSeconds = 0
end

function CarEffects.playLaunch(effects: Effects, quality: Types.ClickQuality)
	for _, smoke in effects.launchSmokes do
		smoke:Emit(LAUNCH_SMOKE_COUNTS[quality])
	end
	if quality == "Good" then
		emitFlames(effects, GOOD_LAUNCH_FLAME_SCALE, ORANGE_FLAME)
	elseif quality == "Perfect" then
		emitFlames(effects, PERFECT_LAUNCH_FLAME_SCALE, ORANGE_FLAME)
		effects.shockWave:Emit(2)
		playFlash(effects, effects.trailColor)
	end
end

-- closeness va da 0 a 1, il momento esatto.
function CarEffects.playShift(effects: Effects, quality: Types.ClickQuality, closeness: number)
	if quality == "Miss" then
		effects.sparks:Emit(SPARK_COUNT)
		effects.gearSeconds = 0
		for _, gear in effects.gears do
			gear.Parent = effects.car
		end
		return
	end
	local isPerfect = quality == "Perfect"
	emitFlames(
		effects,
		FeedbackMath.getFlameScale(quality, closeness),
		if isPerfect then BLUE_FLAME else ORANGE_FLAME
	)
	if isPerfect then
		playFlash(effects, Color3.fromRGB(130, 200, 255))
	end
end

-- Accende o spegne le fiamme di una scena fortunata. La raffica di vento non ne ha; il portale ha solo la
-- sua luce.
function CarEffects.setLuckLook(effects: Effects, look: Types.LuckLook?)
	local isNitro = look == "Nitro"
	local isBurning = isNitro or look == "Fire" or look == "Rocket"
	for _, flame in effects.luckFlames do
		flame.Color = if isNitro then BLUE_FLAME else ORANGE_FLAME
		flame.Enabled = isBurning
	end
	effects.luckLight = nil
	if isBurning then
		effects.luckLight = if isNitro then NITRO_LIGHT_COLOR else FIRE_LIGHT_COLOR
		effects.shockWave:Emit(2)
	elseif look == "Portal" then
		effects.luckLight = PORTAL_LIGHT_COLOR
	end
end

-- Scintille, polvere e un'onda d'urto: l'auto ha sbattuto sull'asfalto.
function CarEffects.playBounce(effects: Effects)
	effects.sparks:Emit(SPARK_COUNT)
	effects.shockWave:Emit(2)
	for _, smoke in effects.launchSmokes do
		smoke:Emit(LAUNCH_SMOKE_COUNTS.Good)
	end
end

function CarEffects.playBurned(effects: Effects)
	effects.hoodSmoke.Enabled = true
	-- La corsa può finire prima del fumo: non si può contare sul prossimo fotogramma.
	task.delay(BURNED_SMOKE_SECONDS, function()
		effects.hoodSmoke.Enabled = false
	end)
end

function CarEffects.setRarity(effects: Effects, rarity: number)
	local stage = FeedbackMath.getTrailStage(rarity)
	if stage ~= effects.trailStage then
		effects.trailStage = stage
		applyTrailStage(effects)
	end
end

-- Va chiamata a ogni fotogramma, dopo aver spostato l'auto. road è il punto dell'asfalto sotto di lei,
-- speed è in metri al secondo; isSkidding se le gomme strisciano.
function CarEffects.update(
	effects: Effects,
	road: CFrame,
	speed: number,
	isSkidding: boolean,
	frameSeconds: number
)
	for _, skid in effects.skids do
		skid.Enabled = isSkidding
	end
	for _, smoke in effects.launchSmokes do
		smoke.Enabled = isSkidding
	end
	local trailStuds = FeedbackMath.getTrailStuds(effects.trailStage, speed)
	for _, carTrail in effects.trails do
		carTrail.trail.MaxLength = trailStuds
	end
	effects.flashSeconds += frameSeconds
	local flashStrength = 1 - math.min(effects.flashSeconds / FLASH_SECONDS, 1)
	local luckLight = effects.luckLight
	if luckLight then
		effects.flash.Enabled = true
		effects.flash.Color = luckLight
		effects.flash.Brightness = LUCK_LIGHT_BRIGHTNESS
	else
		effects.flash.Enabled = flashStrength > 0
		effects.flash.Brightness = FLASH_BRIGHTNESS * flashStrength
	end

	local look = FeedbackConfig.TRAIL_STAGES[effects.trailStage].look
	if look == "Rainbow" then
		updateRainbow(effects, frameSeconds)
	end
	local isBurning = speed >= FIRE_MIN_SPEED and (look == "Flame" or look == "Rainbow")
	for _, fire in effects.fires do
		fire.Enabled = isBurning
	end

	if effects.gearSeconds >= CarMotion.GEAR_SECONDS then
		return
	end
	effects.gearSeconds += frameSeconds
	for index, gear in effects.gears do
		if effects.gearSeconds >= CarMotion.GEAR_SECONDS then
			gear.Parent = nil
		else
			local x, y, z, turn = CarMotion.getGearPose(index, effects.gearSeconds)
			-- Di sbieco, così dalla telecamera si riconoscono i denti.
			gear:PivotTo(
				road
					* CFrame.new(x, y, z)
					* CFrame.Angles(0, math.rad(60), 0)
					* CFrame.Angles(turn, 0, 0)
			)
		end
	end
end

return CarEffects

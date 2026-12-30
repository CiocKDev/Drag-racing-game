--!strict
-- Disegna l'auto: un modello ancorato, senza fisica, spostato via CFrame.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarMotion = require(ReplicatedStorage.Shared.CarMotion)
local DriverModel = require(script.Parent.DriverModel)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)

local GLASS_COLOR = Color3.fromRGB(190, 215, 225)
local WHEEL_COLOR = Color3.fromRGB(35, 35, 35)
-- Quanto la carrozzeria a blocchi scende sotto il centro delle ruote.
local WHEEL_ARCH_HEIGHT = 0.2
local BURNED_SMOKE_SECONDS = 2
-- Attributo delle parti che si verniciano: dice quale dei due colori della vernice prendono.
local PAINT_ATTRIBUTE = "PaintSlot"
local BODY_SLOT = "Body"
local ACCENT_SLOT = "Accent"

-- Attributo dei pezzi che girano con una ruota, come i cerchi: dice il nome della ruota.
local WHEEL_ATTRIBUTE = "Wheel"
local WHEEL_NAMES = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
-- Il dettaglio che si illumina a ogni cambio azzeccato.
local SHIFT_GLOW_DETAIL = "ShiftSpeed4"
local SHIFT_GLOW_SECONDS = 0.6 -- provvisorio
local SHIFT_GLOW_COLOR = Color3.fromRGB(120, 230, 255) -- provvisorio

-- La durata è fissa: più l'auto è veloce, più la scia è lunga.
local TRAIL_SECONDS = 0.6 -- provvisorio
local TRAIL_MAX_STUDS = 160 -- provvisorio
local TRAIL_WIDTH = 0.9 -- provvisorio

local CHARACTER_WAIT_SECONDS = 10

local SPARKLE_COUNT = 24 -- provvisorio
local SPARKLE_SECONDS = 0.9 -- provvisorio

-- Un pezzo che gira: offset è la sua posizione rispetto al centro della ruota, center quella della
-- ruota rispetto all'auto.
type SpinningPart = { part: BasePart, wheelIndex: number, center: Vector3, offset: CFrame }

type GlowPart = { part: BasePart, color: Color3, material: Enum.Material }

-- Lo stato di un'auto in corsa.
type RaceCar = {
	carData: Types.CarData,
	-- Dove sta sulla strada, senza saltelli.
	roadPosition: Vector3,
	distance: number,
	seconds: number,
	-- Secondi dalla partenza; infinito se non è ancora partita.
	launchSeconds: number,
	isEngineOn: boolean,
	wheelRadii: { number },
	wheelAngles: { number },
	spinningParts: { SpinningPart },
	-- Distanza dell'asse posteriore dal centro: l'auto si impenna lì.
	rearAxleZ: number,
	glowParts: { GlowPart },
	glowSeconds: number,
}

local raceCars: { [Model]: RaceCar } = {}

local CarRenderer = {}

local function createPart(
	car: Model,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.Position = position
	part.Color = color
	part.Parent = car
	return part
end

local function createWheel(car: Model, name: string, position: Vector3, diameter: number)
	local size = Vector3.new(1, diameter, diameter)
	local wheel = createPart(car, name, size, position, WHEEL_COLOR)
	-- Il cilindro di Roblox ha già l'asse su X, come una ruota.
	wheel.Shape = Enum.PartType.Cylinder
end

-- L'auto provvisoria a blocchi, con i nomi e il pivot descritti in AGENTS.md.
local function buildBlocks(carData: Types.CarData): Model
	local blocks = carData.blocks
	local bodyColor = Color3.fromHex(carData.colorHex)
	local accentColor = Color3.fromHex(blocks.accentHex)
	local wheelRadius = blocks.wheelDiameter / 2
	local rootHeight = wheelRadius - WHEEL_ARCH_HEIGHT + blocks.height / 2
	local roofHeight = rootHeight + blocks.height / 2

	local car = Instance.new("Model")
	local rootSize = Vector3.new(blocks.width, blocks.height, blocks.length)
	local root = createPart(car, "Root", rootSize, Vector3.new(0, rootHeight, 0), bodyColor)
	-- Pivot al centro, a livello dell'asfalto.
	root.PivotOffset = CFrame.new(0, -rootHeight, 0)
	car.PrimaryPart = root
	root:SetAttribute(PAINT_ATTRIBUTE, BODY_SLOT)

	createPart(
		car,
		"Cabin",
		Vector3.new(blocks.width - 1, blocks.cabinHeight, blocks.cabinLength),
		Vector3.new(0, roofHeight + blocks.cabinHeight / 2, blocks.cabinOffset),
		GLASS_COLOR
	)
	-- Striscia sul cofano, nel secondo colore dell'auto.
	local hoodLength = blocks.length / 2 + blocks.cabinOffset - blocks.cabinLength / 2
	local stripe = createPart(
		car,
		"Stripe",
		Vector3.new(blocks.width / 3, 0.1, hoodLength),
		Vector3.new(0, roofHeight + 0.05, (hoodLength - blocks.length) / 2),
		accentColor
	)
	stripe:SetAttribute(PAINT_ATTRIBUTE, ACCENT_SLOT)
	if blocks.spoilerHeight > 0 then
		local backZ = blocks.length / 2 - 0.8
		local wingHeight = roofHeight + blocks.spoilerHeight
		local wing = createPart(
			car,
			"SpoilerWing",
			Vector3.new(blocks.width, 0.3, 1.6),
			Vector3.new(0, wingHeight, backZ),
			accentColor
		)
		wing:SetAttribute(PAINT_ATTRIBUTE, ACCENT_SLOT)
		local post = createPart(
			car,
			"SpoilerPost",
			Vector3.new(blocks.width / 2, blocks.spoilerHeight, 0.4),
			Vector3.new(0, roofHeight + blocks.spoilerHeight / 2, backZ),
			bodyColor
		)
		post:SetAttribute(PAINT_ATTRIBUTE, BODY_SLOT)
	end

	local wheelX, wheelZ = blocks.width / 2, blocks.length * 0.32
	createWheel(car, "WheelFL", Vector3.new(-wheelX, wheelRadius, -wheelZ), blocks.wheelDiameter)
	createWheel(car, "WheelFR", Vector3.new(wheelX, wheelRadius, -wheelZ), blocks.wheelDiameter)
	createWheel(car, "WheelRL", Vector3.new(-wheelX, wheelRadius, wheelZ), blocks.wheelDiameter)
	createWheel(car, "WheelRR", Vector3.new(wheelX, wheelRadius, wheelZ), blocks.wheelDiameter)

	local function createPoint(name: string, position: Vector3)
		local point = Instance.new("Attachment")
		point.Name = name
		point.Parent = root
		point.WorldPosition = position
	end
	local tailZ = blocks.length / 2
	createPoint("TrailLeft", Vector3.new(-blocks.width * 0.4, rootHeight, tailZ))
	createPoint("TrailRight", Vector3.new(blocks.width * 0.4, rootHeight, tailZ))
	-- Sul tetto: i blocchi sono pieni e dentro non si vedrebbe nessuno.
	createPoint("DriverSeat", Vector3.new(0, roofHeight + blocks.cabinHeight, blocks.cabinOffset))
	return car
end

local function applyPaint(car: Model, paint: Types.PaintData)
	for _, descendant in car:GetDescendants() do
		if descendant:IsA("BasePart") then
			local slot = descendant:GetAttribute(PAINT_ATTRIBUTE)
			if slot == BODY_SLOT then
				descendant.Color = Color3.fromHex(paint.bodyHex)
			elseif slot == ACCENT_SLOT then
				descendant.Color = Color3.fromHex(paint.accentHex)
				if paint.isGlowing then
					descendant.Material = Enum.Material.Neon
				end
			end
		end
	end
end

-- Lascia solo i dettagli dei livelli comprati.
local function applyUpgrades(car: Model, upgrades: Types.CarUpgrades)
	local folder = car:FindFirstChild("Upgrades")
	if not folder then
		return
	end
	local detailNames = UpgradeConfig.getDetailNames(upgrades)
	for _, detail in folder:GetChildren() do
		if not table.find(detailNames, detail.Name) then
			detail:Destroy()
		end
	end
end

-- L'auto con il pivot all'origine, non ancora nel mondo: il suo modello, o i blocchi se non c'è.
-- paintId vuoto lascia il colore originale.
function CarRenderer.build(
	carData: Types.CarData,
	paintId: string,
	upgrades: Types.CarUpgrades
): Model
	local asset = ReplicatedStorage.Assets.Cars:FindFirstChild(carData.id)
	local car = if asset and asset:IsA("Model") then asset:Clone() else buildBlocks(carData)
	car.Name = carData.id
	applyUpgrades(car, upgrades)
	local paint = SouvenirConfig.getPaint(paintId)
	if paint then
		applyPaint(car, paint)
	end
	car:PivotTo(CFrame.identity)
	return car
end

local function createTrail(point: Attachment, colorHex: string)
	local bottom = Instance.new("Attachment")
	bottom.Name = point.Name .. "End"
	bottom.CFrame = point.CFrame * CFrame.new(0, -TRAIL_WIDTH, 0)
	bottom.Parent = point.Parent
	local trail = Instance.new("Trail")
	trail.Attachment0 = point
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(Color3.fromHex(colorHex))
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = TRAIL_SECONDS
	trail.MaxLength = TRAIL_MAX_STUDS
	trail.FaceCamera = true
	trail.LightEmission = 0.6
	trail.LightInfluence = 0
	trail.Parent = point.Parent
end

-- L'auto è ancora con il pivot all'origine: le posizioni nel mondo sono quelle rispetto all'auto.
local function createRaceCar(car: Model, carData: Types.CarData, roadPosition: Vector3): RaceCar
	local raceCar: RaceCar = {
		carData = carData,
		roadPosition = roadPosition,
		distance = 0,
		seconds = 0,
		launchSeconds = math.huge,
		isEngineOn = true,
		wheelRadii = {},
		wheelAngles = {},
		spinningParts = {},
		rearAxleZ = 0,
		glowParts = {},
		glowSeconds = math.huge,
	}
	for index, wheelName in WHEEL_NAMES do
		local wheel = car:FindFirstChild(wheelName) :: BasePart
		local center = wheel.Position
		raceCar.wheelRadii[index] = wheel.Size.Y / 2
		raceCar.wheelAngles[index] = 0
		raceCar.rearAxleZ = math.max(raceCar.rearAxleZ, center.Z)
		for _, descendant in car:GetDescendants() do
			if
				descendant:IsA("BasePart")
				and (descendant == wheel or descendant:GetAttribute(WHEEL_ATTRIBUTE) == wheelName)
			then
				table.insert(raceCar.spinningParts, {
					part = descendant,
					wheelIndex = index,
					center = center,
					offset = descendant.CFrame - center,
				})
			end
		end
	end
	local folder = car:FindFirstChild("Upgrades")
	local glowDetail = folder and folder:FindFirstChild(SHIFT_GLOW_DETAIL)
	if glowDetail then
		for _, part in glowDetail:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(
					raceCar.glowParts,
					{ part = part, color = part.Color, material = part.Material }
				)
			end
		end
	end
	return raceCar
end

-- L'auto al via, nella sua corsia. Va tolta con CarRenderer.destroy.
function CarRenderer.create(
	carData: Types.CarData,
	lane: number,
	paintId: string,
	upgrades: Types.CarUpgrades
): Model
	local car = CarRenderer.build(carData, paintId, upgrades)
	local roadPosition = Vector3.new(RaceMath.getLaneX(lane), 0, RaceMath.getRoadZ(0))
	raceCars[car] = createRaceCar(car, carData, roadPosition)
	car:PivotTo(CFrame.new(roadPosition))
	for _, name in { "TrailLeft", "TrailRight" } do
		local point = car:FindFirstChild(name, true)
		if point and point:IsA("Attachment") then
			createTrail(point, carData.trailHex)
		end
	end
	car.Parent = workspace
	return car
end

function CarRenderer.destroy(car: Model)
	raceCars[car] = nil
	car:Destroy()
end

-- L'auto può essere già stata tolta, se il personaggio ci ha messo tanto.
local function seatDriver(car: Model, character: Model)
	local seat = car:FindFirstChild("DriverSeat", true)
	if not raceCars[car] or not seat or not seat:IsA("Attachment") then
		return
	end
	local driver = DriverModel.create(character, seat.WorldCFrame)
	if driver then
		driver.Parent = car
	end
end

-- Mette al volante l'avatar di chi non è in questo server.
function CarRenderer.addAbsentDriver(car: Model, userId: number)
	task.spawn(function()
		-- any: se fallisce, al posto del modello c'è l'errore.
		local ok, result: any = pcall(function(): any
			return Players:CreateHumanoidModelFromUserId(userId)
		end)
		if not ok then
			warn(`Avatar di {userId} non caricato: {result}`)
			result = Players:CreateHumanoidModelFromDescription(
				Instance.new("HumanoidDescription"),
				Enum.HumanoidRigType.R15
			)
		end
		seatDriver(car, result)
		result:Destroy()
	end)
end

-- Mette al volante l'avatar del giocatore. Se sta ancora comparendo ci sale appena è pronto.
function CarRenderer.addDriver(car: Model, player: Player)
	task.spawn(function()
		-- Il personaggio compare già vestito. CharacterAppearanceLoaded sul client non arriva mai.
		local character = player.Character or player.CharacterAdded:Wait()
		character:WaitForChild("HumanoidRootPart", CHARACTER_WAIT_SECONDS)
		character:WaitForChild("Head", CHARACTER_WAIT_SECONDS)
		seatDriver(car, character)
	end)
end

-- Il punto dell'asfalto sotto l'auto.
function CarRenderer.getRoadPosition(car: Model): Vector3
	return raceCars[car].roadPosition
end

local function updateGlow(raceCar: RaceCar, frameSeconds: number)
	if raceCar.glowSeconds >= SHIFT_GLOW_SECONDS then
		return
	end
	raceCar.glowSeconds += frameSeconds
	local progress = math.min(raceCar.glowSeconds / SHIFT_GLOW_SECONDS, 1)
	for _, glow in raceCar.glowParts do
		glow.part.Material = if progress < 1 then Enum.Material.Neon else glow.material
		glow.part.Color = SHIFT_GLOW_COLOR:Lerp(glow.color, progress)
	end
end

-- Sposta l'auto lungo la sua corsia e la anima. Va chiamata a ogni fotogramma, anche da ferma.
function CarRenderer.update(car: Model, distance: number, frameSeconds: number)
	local raceCar = raceCars[car]
	local travelMeters = distance - raceCar.distance
	raceCar.distance = distance
	raceCar.seconds += frameSeconds
	raceCar.launchSeconds += frameSeconds
	raceCar.roadPosition = Vector3.new(raceCar.roadPosition.X, 0, RaceMath.getRoadZ(distance))
	updateGlow(raceCar, frameSeconds)

	local height, swayDegrees, launchDegrees = 0, 0, 0
	-- Chi ha chiesto a Roblox meno movimento vede l'auto scorrere e basta.
	if raceCar.isEngineOn and not GuiService.ReducedMotionEnabled then
		local style = raceCar.carData.motion
		local speed = if frameSeconds > 0 then math.abs(travelMeters) / frameSeconds else 0
		height, swayDegrees = CarMotion.getBodyPose(style, raceCar.seconds, speed)
		launchDegrees = CarMotion.getLaunchDegrees(style, raceCar.launchSeconds)
	end
	-- L'impennata alza anche le ruote davanti; saltelli e dondolio solo la carrozzeria.
	local chassis = CFrame.new(raceCar.roadPosition)
		* CFrame.new(0, 0, raceCar.rearAxleZ)
		* CFrame.Angles(math.rad(launchDegrees), 0, 0)
		* CFrame.new(0, 0, -raceCar.rearAxleZ)
	car:PivotTo(chassis * CFrame.new(0, height, 0) * CFrame.Angles(0, 0, math.rad(swayDegrees)))

	local travelStuds = travelMeters * RaceMath.STUDS_PER_METER
	for index, radius in raceCar.wheelRadii do
		-- Verso -Z una ruota gira in senso negativo attorno a X.
		raceCar.wheelAngles[index] -= CarMotion.getWheelStep(travelStuds, radius)
	end
	for _, spinning in raceCar.spinningParts do
		spinning.part.CFrame = chassis
			* CFrame.new(spinning.center)
			* CFrame.Angles(raceCar.wheelAngles[spinning.wheelIndex], 0, 0)
			* spinning.offset
	end
end

-- L'auto scatta: il muso si alza.
function CarRenderer.playLaunch(car: Model)
	raceCars[car].launchSeconds = 0
end

-- Con l'ultimo potenziamento del cambio il motore si illumina a ogni cambio azzeccato.
function CarRenderer.playShift(car: Model, quality: Types.ClickQuality)
	if quality ~= "Miss" then
		raceCars[car].glowSeconds = 0
	end
end

-- Scintille attorno a un dettaglio appena comprato. Se l'auto è ancora a blocchi non c'è niente da
-- mostrare.
function CarRenderer.playUpgrade(car: Model, detailName: string)
	local folder = car:FindFirstChild("Upgrades")
	local detail = folder and folder:FindFirstChild(detailName)
	if not detail then
		return
	end
	for _, part in detail:GetDescendants() do
		if part:IsA("BasePart") then
			local sparkles = Instance.new("ParticleEmitter")
			sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
			sparkles.Size = NumberSequence.new(0.8, 0)
			sparkles.Lifetime = NumberRange.new(SPARKLE_SECONDS / 2, SPARKLE_SECONDS)
			sparkles.Speed = NumberRange.new(3, 7)
			sparkles.SpreadAngle = Vector2.new(180, 180)
			sparkles.LightEmission = 1
			sparkles.Enabled = false
			sparkles.Parent = part
			sparkles:Emit(SPARKLE_COUNT)
			task.delay(SPARKLE_SECONDS, sparkles.Destroy, sparkles)
		end
	end
end

-- Fumo dal cofano per la partenza bruciata.
function CarRenderer.playBurnedStart(car: Model)
	raceCars[car].isEngineOn = false
	local root = car.PrimaryPart
	if not root then
		return
	end
	local hood = Instance.new("Attachment")
	hood.Name = "HoodSmoke"
	hood.Position = Vector3.new(0, root.Size.Y / 2, -root.Size.Z / 2 + 1.5)
	hood.Parent = root

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(45, 45, 45))
	smoke.Transparency = NumberSequence.new(0.2, 1)
	smoke.Size = NumberSequence.new(3, 10)
	smoke.Lifetime = NumberRange.new(0.6, 1.1)
	smoke.Speed = NumberRange.new(10, 14)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Rate = 40
	smoke.Parent = hood

	task.delay(BURNED_SMOKE_SECONDS, function()
		hood:Destroy()
	end)
end

return CarRenderer

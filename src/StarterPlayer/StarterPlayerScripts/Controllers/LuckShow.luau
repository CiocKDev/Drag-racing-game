--!strict
-- Il momento fortuna di un'auto, la propria o quella di un avversario: il numero gigante che le gira
-- sopra e la scena dell'evento. Si crea una volta sola insieme all'auto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarRenderer = require(script.Parent.CarRenderer)
local CosmicPortal = require(script.Parent.CosmicPortal)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local LuckMotion = require(ReplicatedStorage.Shared.LuckMotion)
local LuckSceneConfig = require(ReplicatedStorage.Shared.LuckSceneConfig)
local MapView = require(script.Parent.MapView)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TravelMotion = require(ReplicatedStorage.Shared.TravelMotion)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)

-- Il cartello resta grande uguale sullo schermo a ogni distanza: larghezza per ogni stud di lontananza.
local OWN_WIDTH_SHARE = 0.85 -- provvisorio
local OPPONENT_WIDTH_SHARE = 0.4 -- provvisorio
local MIN_WIDTH = 9 -- provvisorio
local HEIGHT_SHARE = 0.3
-- Quanto sta sopra l'asfalto il bordo basso del cartello.
local NUMBER_HEIGHT = 6.2 -- provvisorio

local GUST_COLOR = Color3.fromRGB(205, 245, 255)
local GUST_WIDTH = 0.8 -- provvisorio
local GUST_THICKNESS = 0.12
local GUST_LENGTH, GUST_SLOPE = LuckMotion.getGustPiece()
local GUST_TRANSPARENCY = 0.1 -- provvisorio

-- L'asfalto che si illumina nel Mega Nitro.
local GLOW_COLOR = Color3.fromRGB(40, 130, 255)
local GLOW_SIZE = Vector3.new(10, 0.08, 64) -- provvisorio
local GLOW_CENTER = Vector3.new(0, 0.14, 18) -- provvisorio
local GLOW_TRANSPARENCY = 0.35 -- provvisorio
local GLOW_FADE_SECONDS = 0.3 -- provvisorio

-- Il modello in Assets/VFX: base sull'origine, ugello in alto.
local BOTTLE_NAME = "NitroBottle"
local BOTTLE_SIDE_STUDS = 1.2 -- provvisorio
-- Quanto sta dietro il muso.
local BOTTLE_BACK_STUDS = 2 -- provvisorio
local BOTTLE_FLAME = ColorSequence.new(Color3.fromRGB(150, 220, 255), Color3.fromRGB(20, 60, 255))
-- Più piccola di così perderebbe le proporzioni.
local MIN_SCALE = 0.1

-- Il modello in Assets/VFX: pivot dove si aggancia al tetto, punta verso -Z, ugello dietro.
local ROCKET_NAME = "CrazyRocket"
local ROCKET_FLAME = ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 70, 20))
-- Dov'è la fiamma se manca il modello.
local ROCKET_DEFAULT_NOZZLE = Vector3.new(0, 1.5, 4)

type Bottle = { model: Model, side: number, flame: ParticleEmitter }

export type Show = {
	car: Model,
	isOwn: boolean,
	board: BillboardGui,
	numberLabel: TextLabel,
	nameLabel: TextLabel,
	numberScale: UIScale,
	-- Il numero sul cartello e quando cambia.
	shownRarity: number,
	nextSpinSeconds: number,
	gusts: { Part },
	glow: Part,
	bottles: { Bottle },
	-- Dove sta la base delle bombole, rispetto all'auto.
	hoodPosition: Vector3,
	-- La scena accesa sull'auto; nil se nessuna.
	look: Types.LuckLook?,
	-- Dove si aggancia il razzo, rispetto all'auto. Il modello è nil se manca in Assets/VFX.
	roofPosition: Vector3,
	rocket: Model?,
	rocketFlame: Part,
	nozzlePosition: Vector3,
	portal: CosmicPortal.Portal,
	-- Dove si è aperto il portale da cui l'auto esce; nil prima dell'uscita.
	exitCenter: CFrame?,
	-- I metri a cui inizia il viaggio sulla mappa.
	departureDistance: number,
}

local LuckShow = {}

local function createPart(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Size = size
	part.Color = color
	return part
end

-- Senza modello la scena resta con le sole fiamme.
local function createBottles(): { Bottle }
	local bottles: { Bottle } = {}
	local asset = ReplicatedStorage.Assets.VFX:FindFirstChild(BOTTLE_NAME)
	if not asset or not asset:IsA("Model") then
		return bottles
	end
	for _, side in { -1, 1 } do
		local model = asset:Clone()
		model:PivotTo(CFrame.identity)
		local center, size = model:GetBoundingBox()
		local nozzle = Instance.new("Attachment")
		nozzle.Name = "Nozzle"
		nozzle.Parent = model:FindFirstChildWhichIsA("BasePart", true)
		nozzle.WorldCFrame = CFrame.new(0, center.Y + size.Y / 2, 0)
		local flame = Instance.new("ParticleEmitter")
		flame.Texture = "rbxasset://textures/particles/fire_main.dds"
		flame.Color = BOTTLE_FLAME
		flame.LockedToPart = true
		flame.LightEmission = 1
		flame.LightInfluence = 0
		flame.Lifetime = NumberRange.new(0.15, 0.35)
		flame.Rate = 45
		flame.Speed = NumberRange.new(14, 26)
		flame.SpreadAngle = Vector2.new(8, 8)
		flame.Rotation = NumberRange.new(0, 360)
		flame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.4, 2.4),
			NumberSequenceKeypoint.new(1, 0),
		})
		flame.Transparency = NumberSequence.new(0.1, 1)
		flame.Enabled = false
		flame.Parent = nozzle
		table.insert(bottles, { model = model, side = side, flame = flame })
	end
	return bottles
end

local function getRocketAsset(): Model?
	local asset = ReplicatedStorage.Assets.VFX:FindFirstChild(ROCKET_NAME)
	return if asset and asset:IsA("Model") then asset else nil
end

-- La fiamma del razzo: un punto invisibile che la lascia dietro di sé.
local function createRocketFlame(): Part
	local part = createPart("RocketFlame", Vector3.one, GLOW_COLOR)
	part.Transparency = 1
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ROCKET_FLAME
	flame.EmissionDirection = Enum.NormalId.Back
	flame.LockedToPart = true
	flame.LightEmission = 1
	flame.LightInfluence = 0
	flame.Lifetime = NumberRange.new(0.2, 0.4)
	flame.Rate = 90
	flame.Speed = NumberRange.new(30, 50)
	flame.SpreadAngle = Vector2.new(10, 10)
	flame.Rotation = NumberRange.new(0, 360)
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.5),
		NumberSequenceKeypoint.new(0.3, 4),
		NumberSequenceKeypoint.new(1, 0),
	})
	flame.Transparency = NumberSequence.new(0.1, 1)
	flame.Parent = part
	return part
end

-- isOwn se è l'auto di chi guarda. Va tolto con LuckShow.destroy.
function LuckShow.create(car: Model, carData: Types.CarData, isOwn: boolean): Show
	local root = car.PrimaryPart :: BasePart
	local board = Instance.new("BillboardGui")
	board.Name = "LuckNumber"
	board.Adornee = root
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Enabled = false
	board.Parent = car
	local numberLabel =
		UIElements.createLabel(board, "Number", UDim2.fromScale(0.5, 0), UDim2.fromScale(1, 0.62))
	-- Così può superare i 100 punti.
	numberLabel.RichText = true
	local numberScale = Instance.new("UIScale")
	numberScale.Parent = numberLabel
	local nameLabel = UIElements.createLabel(
		board,
		"EventName",
		UDim2.fromScale(0.5, 0.64),
		UDim2.fromScale(1, 0.36)
	)
	nameLabel.RichText = true

	local gusts: { Part } = {}
	for index = 1, LuckSceneConfig.GUST_ARM_COUNT * LuckSceneConfig.GUST_ARM_PIECES do
		local size = Vector3.new(GUST_THICKNESS, GUST_WIDTH, GUST_LENGTH)
		gusts[index] = createPart("Gust", size, GUST_COLOR)
	end
	local rootOffset = car:GetPivot():ToObjectSpace(root.CFrame)
	local rocketAsset = getRocketAsset()
	local rocket = if rocketAsset then rocketAsset:Clone() else nil
	local nozzlePosition = ROCKET_DEFAULT_NOZZLE
	if rocket then
		rocket:PivotTo(CFrame.identity)
		local center, size = rocket:GetBoundingBox()
		nozzlePosition = Vector3.new(0, center.Y, center.Z + size.Z / 2)
	end
	return {
		car = car,
		isOwn = isOwn,
		board = board,
		numberLabel = numberLabel,
		nameLabel = nameLabel,
		numberScale = numberScale,
		shownRarity = 0,
		nextSpinSeconds = 0,
		gusts = gusts,
		glow = createPart("NitroGlow", GLOW_SIZE, GLOW_COLOR),
		bottles = createBottles(),
		hoodPosition = Vector3.new(
			0,
			CarRenderer.getHoodHeight(carData),
			rootOffset.Z - root.Size.Z / 2 + BOTTLE_BACK_STUDS
		),
		look = nil,
		roofPosition = Vector3.new(0, rootOffset.Y + root.Size.Y / 2, rootOffset.Z),
		rocket = rocket,
		rocketFlame = createRocketFlame(),
		nozzlePosition = nozzlePosition,
		portal = CosmicPortal.create(),
		exitCenter = nil,
		departureDistance = 0,
	}
end

function LuckShow.destroy(show: Show)
	-- Quelli nascosti non sono dentro l'auto.
	show.glow:Destroy()
	for _, gust in show.gusts do
		gust:Destroy()
	end
	for _, bottle in show.bottles do
		bottle.model:Destroy()
	end
	if show.rocket then
		show.rocket:Destroy()
	end
	show.rocketFlame:Destroy()
	show.portal.model:Destroy()
end

-- Prepara la copia dell'auto per la mappa in miniatura.
function LuckShow.prepareMap(show: Show, timeline: Types.LuckTimeline)
	local rocket = if timeline.look == "Rocket" then getRocketAsset() else nil
	MapView.prepare(show.car, timeline.look, rocket, show.roofPosition)
end

local function setShown(show: Show, instance: Instance, isShown: boolean)
	if (instance.Parent ~= nil) ~= isShown then
		instance.Parent = if isShown then show.car else nil
	end
end

local function updateNumber(
	show: Show,
	timeline: Types.LuckTimeline?,
	luckResult: Types.LuckResult?,
	elapsedSeconds: number
)
	local isShown = timeline ~= nil
		and elapsedSeconds < timeline.landSeconds + LuckSceneConfig.NUMBER_SECONDS
	show.board.Enabled = isShown
	if not timeline or not isShown then
		show.shownRarity = 0
		show.nextSpinSeconds = 0
		return
	end
	local progress = LuckMotion.getSpinProgress(timeline, elapsedSeconds)
	local hasLanded = luckResult ~= nil and progress >= 1
	if hasLanded or elapsedSeconds >= show.nextSpinSeconds then
		-- Senza risposta del server gira con le prime cifre.
		local rarity = if luckResult
			then luckResult.rarity
			else 10 ^ LuckSceneConfig.FIRST_DIGIT_COUNT - 1
		show.shownRarity = LuckMotion.getSpinRarity(rarity, progress, math.random())
		show.nextSpinSeconds = elapsedSeconds + LuckMotion.getSpinInterval(progress)
	end
	local scale, shakeDegrees = LuckMotion.getSpinPose(LuckMotion.getDigitCount(show.shownRarity))
	local label = show.numberLabel
	label.Text = Texts.formatRarity(show.shownRarity)
	label.TextColor3 = UIController.getRarityColor(show.shownRarity)
	if hasLanded and luckResult then
		local name = Texts.EVENT_NAMES[luckResult.eventId]
		-- Senza evento niente rimbalzo: sembrerebbe una vittoria.
		if name then
			scale *= FeedbackMath.getBounceScale(elapsedSeconds - timeline.landSeconds, false)
		end
		label.Rotation = 0
		show.nameLabel.Text = name or ""
		show.nameLabel.TextColor3 = label.TextColor3
	else
		label.Rotation = shakeDegrees * (2 * math.random() - 1)
		show.nameLabel.Text = ""
	end
	show.numberScale.Scale = scale
end

-- Va chiamata dopo aver spostato la telecamera: altrimenti il cartello cambia misura un attimo dopo.
local function updateBoardSize(show: Show)
	local camera = workspace.CurrentCamera
	local root = show.board.Adornee :: BasePart
	if not show.board.Enabled or not camera then
		return
	end
	local distance = (camera.CFrame.Position - root.Position).Magnitude
	local share = if show.isOwn then OWN_WIDTH_SHARE else OPPONENT_WIDTH_SHARE
	local width = math.max(distance * share, MIN_WIDTH)
	local height = width * HEIGHT_SHARE
	show.board.Size = UDim2.fromScale(width, height)
	show.board.StudsOffsetWorldSpace =
		Vector3.new(0, NUMBER_HEIGHT - root.Position.Y + height / 2, 0)
end

local function updateGusts(show: Show, road: CFrame, seconds: number, sceneSeconds: number)
	for index, gust in show.gusts do
		local x, y, z, angle, opacity = nil, 0, 0, 0, 0
		if show.look == "Gust" then
			x, y, z, angle, opacity = LuckMotion.getGust(index, seconds, sceneSeconds)
		end
		setShown(show, gust, x ~= nil)
		if x then
			gust.CFrame = road
				* CFrame.new(x, y, z)
				* CFrame.Angles(0, 0, angle)
				* CFrame.Angles(GUST_SLOPE, 0, 0)
			gust.Transparency = 1 - (1 - GUST_TRANSPARENCY) * opacity
		end
	end
end

local function updateNitro(show: Show, road: CFrame, seconds: number, sceneSeconds: number)
	local isNitro = show.look == "Nitro"
	setShown(show, show.glow, isNitro)
	if isNitro then
		local opacity =
			math.clamp(math.min(seconds, sceneSeconds - seconds) / GLOW_FADE_SECONDS, 0, 1)
		-- Pulsa come la fiamma.
		opacity *= 0.85 + 0.15 * math.sin(seconds * 40)
		show.glow.CFrame = road * CFrame.new(GLOW_CENTER)
		show.glow.Transparency = 1 - (1 - GLOW_TRANSPARENCY) * opacity
	end
	local scale, tiltDegrees = 0, 0
	if isNitro then
		scale, tiltDegrees = LuckMotion.getBottlePose(seconds, sceneSeconds)
	end
	local body = show.car:GetPivot()
	for _, bottle in show.bottles do
		setShown(show, bottle.model, scale > 0)
		bottle.flame.Enabled = scale > 0 and seconds >= LuckSceneConfig.BOTTLE_POP_SECONDS
		if scale > 0 then
			bottle.model:ScaleTo(math.max(scale, MIN_SCALE))
			bottle.model:PivotTo(
				body
					* CFrame.new(show.hoodPosition)
					* CFrame.new(bottle.side * BOTTLE_SIDE_STUDS, 0, 0)
					* CFrame.Angles(math.rad(tiltDegrees), 0, 0)
			)
		end
	end
end

-- Fuori dall'auto: dentro, finirebbero anche nella sua copia sulla mappa in miniatura.
local function setInWorld(instance: Instance, isShown: boolean)
	if (instance.Parent ~= nil) ~= isShown then
		instance.Parent = if isShown then workspace else nil
	end
end

local function updateRocket(show: Show, timeline: Types.LuckTimeline?, elapsedSeconds: number)
	local height, z, rollDegrees = TravelMotion.getRocketPose(timeline, elapsedSeconds)
	setInWorld(show.rocketFlame, height ~= nil)
	if show.rocket then
		setInWorld(show.rocket, height ~= nil)
	end
	if not height then
		return
	end
	local rocketFrame = show.car:GetPivot()
		* CFrame.new(show.roofPosition + Vector3.new(0, height, z))
		* CFrame.Angles(0, 0, math.rad(rollDegrees))
	show.rocketFlame.CFrame = rocketFrame * CFrame.new(show.nozzlePosition)
	if show.rocket then
		show.rocket:PivotTo(rocketFrame)
	end
end

local function updatePortal(
	show: Show,
	timeline: Types.LuckTimeline?,
	road: CFrame,
	elapsedSeconds: number
)
	local openness, z = TravelMotion.getPortalPose(timeline, elapsedSeconds)
	local center = road * CFrame.new(0, LuckSceneConfig.PORTAL_CENTER_HEIGHT, z)
	if openness > 0 and timeline and elapsedSeconds >= timeline.travelEndSeconds then
		center = show.exitCenter or center
		show.exitCenter = center
	else
		show.exitCenter = nil
	end
	CosmicPortal.update(
		show.portal,
		workspace,
		center,
		LuckSceneConfig.PORTAL_RADIUS,
		openness,
		elapsedSeconds
	)
end

-- Va chiamata a ogni fotogramma dopo aver spostato l'auto. timeline è nil se non è il momento fortuna.
function LuckShow.update(
	show: Show,
	timeline: Types.LuckTimeline?,
	luckResult: Types.LuckResult?,
	elapsedSeconds: number
)
	updateNumber(show, timeline, luckResult, elapsedSeconds)
	updateBoardSize(show)
	local seconds, sceneSeconds = 0, 0
	local look: Types.LuckLook? = nil
	if timeline and timeline.look and elapsedSeconds >= timeline.sceneStartSeconds then
		seconds = elapsedSeconds - timeline.sceneStartSeconds
		sceneSeconds = timeline.sceneEndSeconds - timeline.sceneStartSeconds
		look = if seconds < sceneSeconds then timeline.look else nil
	end
	if look ~= show.look then
		show.look = look
		CarRenderer.setLuckLook(show.car, look)
	end
	local road = CFrame.new(CarRenderer.getRoadPosition(show.car))
	updateGusts(show, road, seconds, sceneSeconds)
	updateNitro(show, road, seconds, sceneSeconds)
	updateRocket(show, timeline, elapsedSeconds)
	updatePortal(show, timeline, road, elapsedSeconds)
	if timeline and elapsedSeconds < timeline.travelStartSeconds then
		show.departureDistance = RaceMath.getRoadDistance(road.Position.Z)
	end
	-- Vale dal prossimo fotogramma: l'auto è già stata spostata.
	CarRenderer.setLuckPose(
		show.car,
		if TravelMotion.hasTravel(timeline)
			then TravelMotion.getCarPose(timeline, elapsedSeconds)
			else nil
	)
end

-- Quante cifre ha il numero che gira; 0 se non si vede.
function LuckShow.getDigitCount(show: Show): number
	return if show.shownRarity > 0 then LuckMotion.getDigitCount(show.shownRarity) else 0
end

return LuckShow

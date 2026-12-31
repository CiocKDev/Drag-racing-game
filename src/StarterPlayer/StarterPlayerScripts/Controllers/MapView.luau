--!strict
-- La mappa intera in miniatura, che si vede negli eventi molto rari: una piattaforma per zona, con il suo
-- modello di Assets/MapLOD se c'è, e una copia ingrandita dell'auto che la attraversa. Sta lontano dalla
-- strada, oltre la sua fine: nessuna delle due si vede dall'altra.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmicPortal = require(script.Parent.CosmicPortal)
local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local LuckSceneConfig = require(ReplicatedStorage.Shared.LuckSceneConfig)
local PortalShape = require(ReplicatedStorage.Shared.PortalShape)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local TravelMotion = require(ReplicatedStorage.Shared.TravelMotion)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local ORIGIN = Vector3.new(-20000, 0, RaceMath.getRoadZ(ZoneConfig.ROAD_LENGTH) - 8000)

local ZONE_STUDS = LuckSceneConfig.MAP_ZONE_STUDS
local WIDTH_STUDS = LuckSceneConfig.MAP_WIDTH_STUDS
local PLATFORM_HEIGHT = 7 -- provvisorio
-- Tra una piattaforma e l'altra.
local PLATFORM_GAP = 2 -- provvisorio
local ROAD_WIDTH = 15 -- provvisorio
local ROAD_TOP = 0.4
-- I modelli di MapLOD sono larghi 1000 studs: qui larghezza e altezza si riducono meno della lunghezza.
local LOD_SCALE = WIDTH_STUDS / 1000
local LOD_ROAD_HALF_WIDTH = 60
-- Ciò che sta tra la telecamera e la strada è più basso, per non coprire l'auto.
local FRONT_HEIGHT_SHARE = 0.3 -- provvisorio
local GATE_SCALE = 0.3 -- provvisorio
-- Colline tonde dietro la strada, per le zone che non hanno ancora il modello: X e Z da 0 a 1, diametro.
local HILLS = { { 0.2, 0.55, 24 }, { 0.48, 0.8, 32 }, { 0.78, 0.5, 20 } } -- provvisorio

local STAR_COUNT = 70 -- provvisorio
local STAR_AREA = Vector3.new(1500, 420, 260) -- provvisorio

local PORTAL_RADIUS = 20 -- provvisorio
-- Di sbieco: di taglio, dalla telecamera, sarebbe solo una linea.
local PORTAL_TURN = CFrame.Angles(0, math.rad(35), 0)
local COMET_DIAMETER = 9 -- provvisorio
local PORTAL_COLOR = Color3.fromRGB(120, 220, 255)
local ROCKET_COLOR = Color3.fromRGB(255, 170, 60)
local TRAIL_SECONDS = 0.8 -- provvisorio
-- Le scintille a ogni rimbalzo del razzo.
local BURST_SPARKS = 24 -- provvisorio

type Toy = {
	car: Model,
	model: Model,
	look: Types.LuckLook?,
	fromX: number,
	toX: number,
}

local folder: Folder
local comet: Part
local cometTrail: Trail
local burst: ParticleEmitter
local entryPortal: CosmicPortal.Portal
local exitPortal: CosmicPortal.Portal
local toy: Toy? = nil
-- true mentre la si guarda.
local isShown = false
local shownHopCount = 0

local MapView = {}

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	isNeon: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = if isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Parent = parent
	return part
end

-- Copia un pezzo rimpicciolito in modo diverso nelle tre direzioni della zona.
local function addScaledPart(
	parent: Instance,
	part: BasePart,
	offset: CFrame,
	start: CFrame,
	scale: Vector3
)
	local position = offset.Position
	if position.X > LOD_ROAD_HALF_WIDTH then
		scale *= Vector3.new(1, FRONT_HEIGHT_SHARE, 1)
	end
	local copy = part:Clone()
	copy:ClearAllChildren()
	copy.Size = Vector3.new(
		part.Size.X * (offset.XVector * scale).Magnitude,
		part.Size.Y * (offset.YVector * scale).Magnitude,
		part.Size.Z * (offset.ZVector * scale).Magnitude
	)
	copy.CFrame = start * CFrame.new(position * scale) * offset.Rotation
	copy.CastShadow = false
	copy.Parent = parent
end

-- start è l'inizio della zona, a livello della strada, con la zona che si estende verso -Z.
local function addZoneModel(parent: Instance, template: Model, start: CFrame)
	local lengthStuds = template:GetAttribute("LengthStuds") :: number
	local scale = Vector3.new(LOD_SCALE, LOD_SCALE, ZONE_STUDS / lengthStuds)
	local pivot = template:GetPivot()
	for _, part in template:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			addScaledPart(parent, part, pivot:ToObjectSpace(part.CFrame), start, scale)
		end
	end
end

local function addHills(parent: Instance, zone: Types.ZoneData, start: CFrame)
	local color = Color3.fromHex(zone.colorHex)
	for index, hill in HILLS do
		local along, back, diameter = hill[1], hill[2], hill[3]
		local position = Vector3.new(-WIDTH_STUDS / 2 * back, 0, -ZONE_STUDS * along)
		local shade = if index % 2 == 0 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
		local ball = createPart(
			parent,
			"Hill",
			Vector3.one * diameter,
			start * CFrame.new(position),
			color:Lerp(shade, 0.2),
			false
		)
		ball.Shape = Enum.PartType.Ball
	end
end

local function addGate(parent: Instance, portal: Types.ZonePortal, start: CFrame)
	local colors = {
		Frame = Color3.fromHex(portal.frameHex),
		Glow = Color3.fromHex(portal.glowHex),
		Ornament = Color3.fromHex(portal.ornamentHex),
	}
	for _, piece in PortalShape.getPieces(portal) do
		-- Il velo non si vedrebbe: la telecamera guarda i portali di lato.
		if piece.role ~= "Veil" then
			local part = createPart(
				parent,
				piece.role,
				Vector3.new(piece.width, piece.height, piece.depth) * GATE_SCALE,
				start
					* CFrame.new(piece.x * GATE_SCALE, piece.y * GATE_SCALE, 0)
					* CFrame.Angles(0, 0, math.rad(piece.tiltDegrees)),
				colors[piece.role],
				piece.role ~= "Frame"
			)
			if piece.shape == "Ball" then
				part.Shape = Enum.PartType.Ball
			end
		end
	end
end

local function createZone(zoneIndex: number, zone: Types.ZoneData)
	local model = Instance.new("Model")
	model.Name = zone.id
	-- La zona si estende verso destra: il suo -Z è +X del mondo.
	local start = CFrame.new(ORIGIN + Vector3.new(TravelMotion.getMapZoneX(zoneIndex), 0, 0))
		* CFrame.Angles(0, math.rad(-90), 0)
	local center = start * CFrame.new(0, 0, -ZONE_STUDS / 2)
	createPart(
		model,
		"Platform",
		Vector3.new(WIDTH_STUDS, PLATFORM_HEIGHT, ZONE_STUDS - PLATFORM_GAP),
		center * CFrame.new(0, -PLATFORM_HEIGHT / 2 - 0.2, 0),
		Color3.fromHex(zone.colorHex),
		false
	)
	createPart(
		model,
		"Road",
		Vector3.new(ROAD_WIDTH, 0.6, ZONE_STUDS),
		center * CFrame.new(0, ROAD_TOP - 0.3, 0),
		Color3.fromHex(zone.look.lineHex),
		true
	)
	local template = ReplicatedStorage.Assets.MapLOD:FindFirstChild(zone.id)
	if template and template:IsA("Model") then
		addZoneModel(model, template, start)
	else
		addHills(model, zone, start)
	end
	if zone.portal then
		addGate(model, zone.portal, start)
	end
	model.Parent = folder
end

local function createStars()
	-- Sempre uguali: il cielo non cambia da una volta all'altra.
	local random = Random.new(7)
	for _ = 1, STAR_COUNT do
		local place = Vector3.new(random:NextNumber(), random:NextNumber(), random:NextNumber())
		local position = (place - Vector3.new(0.5, 0.8, 1)) * STAR_AREA
		createPart(
			folder,
			"Star",
			Vector3.one * random:NextNumber(1, 3.5),
			CFrame.new(ORIGIN + position - Vector3.new(0, 0, WIDTH_STUDS)),
			Color3.new(1, 1, 1),
			true
		)
	end
end

local function createTrail(part: BasePart, halfWidth: number, color: Color3): Trail
	local trail = Instance.new("Trail")
	for index, side in { -1, 1 } do
		local point = Instance.new("Attachment")
		point.Position = Vector3.new(0, side * halfWidth, 0)
		point.Parent = part
		if index == 1 then
			trail.Attachment0 = point
		else
			trail.Attachment1 = point
		end
	end
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = TRAIL_SECONDS
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = part
	return trail
end

local function removeToy()
	if toy then
		toy.model:Destroy()
		toy = nil
	end
end

-- Prepara la copia dell'auto. Va chiamata prima del viaggio: durante, farebbe uno scatto. Se è già pronta
-- non fa niente. rocket è il modello da mettere sul tetto, che sta in roofPosition rispetto all'auto.
function MapView.prepare(car: Model, look: Types.LuckLook?, rocket: Model?, roofPosition: Vector3)
	if toy and toy.car == car then
		return
	end
	removeToy()
	local model = car:Clone()
	model.Name = "MapToy"
	for _, instance in model:GetDescendants() do
		if
			instance:IsA("ParticleEmitter")
			or instance:IsA("Trail")
			or instance:IsA("Beam")
			or instance:IsA("Light")
			or instance:IsA("LayerCollector")
		then
			instance:Destroy()
		end
	end
	if rocket then
		local copy = rocket:Clone()
		copy.Name = "MapRocket"
		copy:PivotTo(model:GetPivot() * CFrame.new(roofPosition))
		copy.Parent = model
	end
	model:ScaleTo(model:GetScale() * LuckSceneConfig.MAP_CAR_SCALE)
	toy = { car = car, model = model, look = look, fromX = 0, toX = 0 }
end

-- Inizia il viaggio da fromDistance a toDistance, in metri.
local function begin(shownToy: Toy, fromDistance: number, toDistance: number)
	isShown = true
	shownHopCount = 0
	shownToy.fromX = TravelMotion.getMapX(fromDistance)
	shownToy.toX = TravelMotion.getMapX(toDistance)
	local color = if shownToy.look == "Portal" then PORTAL_COLOR else ROCKET_COLOR
	cometTrail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	burst.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	comet.Color = color
end

local function toWorld(x: number, height: number): Vector3
	return ORIGIN + Vector3.new(x, ROAD_TOP + height, 0)
end

local function updatePortals(shownToy: Toy, share: number, seconds: number)
	local entry, exit = 0, 0
	if shownToy.look == "Portal" then
		entry = 1 - math.clamp((share - LuckSceneConfig.MAP_HIDDEN_FROM) / 0.15, 0, 1)
		exit = math.clamp((share - LuckSceneConfig.MAP_HIDDEN_TO + 0.25) / 0.2, 0, 1)
	end
	for _, side in
		{
			{ portal = entryPortal, x = shownToy.fromX, openness = entry },
			{ portal = exitPortal, x = shownToy.toX, openness = exit },
		}
	do
		local center = CFrame.new(toWorld(side.x, PORTAL_RADIUS * 0.8)) * PORTAL_TURN
		CosmicPortal.update(side.portal, folder, center, PORTAL_RADIUS, side.openness, seconds)
	end
end

-- Va chiamata a ogni fotogramma del viaggio, dopo prepare. Restituisce l'inquadratura e il punto del mondo a
-- cui si riferisce; nil se non c'è un'auto pronta.
function MapView.update(
	timeline: Types.LuckTimeline,
	elapsedSeconds: number,
	fromDistance: number
): (Types.CameraShot?, Vector3)
	local shownToy = toy
	local camera = workspace.CurrentCamera
	if not shownToy or not camera then
		return nil, ORIGIN
	end
	local isFirstFrame = not isShown
	if isFirstFrame then
		begin(shownToy, fromDistance, timeline.goalDistance)
	end
	local share = TravelMotion.getTravelShare(timeline, elapsedSeconds)
	local look, fromX, toX = shownToy.look, shownToy.fromX, shownToy.toX
	local pose = TravelMotion.getToyPose(look, share, fromX, toX)
	local position = toWorld(pose.x, pose.height)
	-- Il muso dell'auto è verso -Z: sulla mappa si corre verso +X. L'auto nel portale è alla sua altezza solo da
	-- cometa: entra ed esce a terra.
	local carHeight = if look == "Portal" then 0 else pose.height
	shownToy.model:PivotTo(
		CFrame.new(toWorld(pose.x, carHeight))
			* CFrame.Angles(0, math.rad(-90), 0)
			* CFrame.Angles(math.rad(pose.noseDegrees), 0, 0)
			* CFrame.Angles(0, 0, math.rad(pose.rollDegrees))
	)
	local isToyShown = not pose.isHidden
	if (shownToy.model.Parent ~= nil) ~= isToyShown then
		shownToy.model.Parent = if isToyShown then folder else nil
	end
	-- La cometa porta la scia: nel portale si vede lei, col razzo sta dentro l'auto.
	comet.CFrame = CFrame.new(position + Vector3.new(0, 4, 0))
	comet.Transparency = if pose.isHidden then 0 else 1
	if isFirstFrame then
		-- Arriva da un altro punto della mappa: la scia non deve attraversarla.
		cometTrail:Clear()
	end
	cometTrail.Enabled = look == "Rocket" or pose.isHidden
	if look == "Rocket" then
		if pose.hopCount > shownHopCount then
			burst:Emit(BURST_SPARKS)
		end
		shownHopCount = pose.hopCount
	end
	local seconds = elapsedSeconds - timeline.travelStartSeconds
	updatePortals(shownToy, share, seconds)
	local viewport = camera.ViewportSize
	return TravelMotion.getMapShot(
		seconds,
		timeline.travelEndSeconds - timeline.travelStartSeconds,
		pose.x,
		viewport.X / math.max(viewport.Y, 1),
		FeedbackConfig.FIELD_OF_VIEW_DEGREES
	),
		ORIGIN
end

-- Fine del viaggio, o della gara.
function MapView.hide()
	if not isShown and not toy then
		return
	end
	isShown = false
	removeToy()
	comet.Transparency = 1
	cometTrail.Enabled = false
	for _, portal in { entryPortal, exitPortal } do
		CosmicPortal.update(portal, folder, CFrame.new(ORIGIN), PORTAL_RADIUS, 0, 0)
	end
end

function MapView.init()
	folder = Instance.new("Folder")
	folder.Name = "MapView"
	for zoneIndex, zone in ZoneConfig.ZONES do
		createZone(zoneIndex, zone)
	end
	createStars()
	comet = createPart(
		folder,
		"Comet",
		Vector3.one * COMET_DIAMETER,
		CFrame.new(ORIGIN),
		PORTAL_COLOR,
		true
	)
	comet.Shape = Enum.PartType.Ball
	comet.Transparency = 1
	cometTrail = createTrail(comet, 4, ROCKET_COLOR)
	burst = Instance.new("ParticleEmitter")
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	burst.Enabled = false
	burst.Lifetime = NumberRange.new(0.3, 0.6)
	burst.Speed = NumberRange.new(30, 60)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Size = NumberSequence.new(7, 0)
	burst.LightEmission = 1
	burst.LightInfluence = 0
	burst.Parent = comet
	entryPortal = CosmicPortal.create()
	exitPortal = CosmicPortal.create()
	folder.Parent = workspace
end

return MapView

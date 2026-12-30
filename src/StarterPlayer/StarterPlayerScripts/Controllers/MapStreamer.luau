--!strict
-- La strada: pochi moduli creati una volta sola, che da dietro l'auto tornano davanti e prendono i
-- colori della zona in cui finiscono. Ai lati ci pensa ZoneScenery, a portali e archi RoadLandmarks.
-- Sopra, il cartello del record.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local RoadLandmarks = require(script.Parent.RoadLandmarks)
local SpectacleMotion = require(ReplicatedStorage.Shared.SpectacleMotion)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneAtmosphere = require(script.Parent.ZoneAtmosphere)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)
local ZoneScenery = require(script.Parent.ZoneScenery)
local ZoneTransition = require(ReplicatedStorage.Shared.ZoneTransition)

local MODULES_BEHIND = 1
-- A questa distanza un modulo che compare è alto pochi pixel: non si nota.
local MODULES_AHEAD = 13
local MODULE_COUNT = MODULES_BEHIND + 1 + MODULES_AHEAD

local MODULE_STUDS = ZoneConfig.MODULE_LENGTH * RaceMath.STUDS_PER_METER
local ROAD_WIDTH_STUDS = RaceConfig.LANE_COUNT * RaceConfig.LANE_WIDTH_STUDS
local GROUND_WIDTH_STUDS = 1000
-- Blocchi chiari sugli spartitraffico e paletti: fanno percepire la velocità.
local BLOCKS_PER_MODULE = 5
local POSTS_PER_MODULE = 2

local ROAD_COLOR = Color3.fromRGB(80, 80, 85)
local LIGHT_COLOR = Color3.fromRGB(235, 235, 235)
local SIGN_COLOR = Color3.fromRGB(35, 35, 40)

local RECORD_COLOR = Color3.fromRGB(255, 200, 40)
-- Appena sopra la telecamera, che ci passa sotto: più in alto lo coprirebbe il nome della zona.
local RECORD_BOARD_BOTTOM = 14
local RECORD_BOARD_HEIGHT = 12
-- Oltre i moduli visibili: il cartello si deve leggere appena compare.
local RECORD_VISIBLE_STUDS = 5000

-- La strada semplice per gli zoom: copre anche le auto oltre i moduli. Sta appena sotto, così dove ci sono
-- i moduli non si vede.
local FAR_SEGMENT_STUDS = 2000
local FAR_SEGMENTS_EACH_WAY = 5
local FAR_ROAD_DEPTH = 0.55

-- Un pezzo a bordo strada che il vento dell'auto piega attorno alla sua base.
type WindPart = {
	part: Part,
	-- La base rispetto all'inizio del modulo, e il pezzo rispetto alla base.
	base: CFrame,
	offset: CFrame,
	-- Metri tra l'inizio del modulo e la base.
	meter: number,
	degrees: number,
}

type FarSegment = { road: Part, ground: Part }

type RoadModule = {
	-- Posto sulla strada: il modulo 0 inizia al via. nil finché non è stato posato.
	index: number?,
	model: Model,
	road: Part,
	ground: Part,
	coloredParts: { Part },
	signParts: { Part },
	windParts: { WindPart },
	signGui: SurfaceGui,
	signLabel: TextLabel,
}

local roadModules: { RoadModule } = {}

-- nil finché la strada non è stata posata la prima volta.
local transition: ZoneTransition.State? = nil

local road: Model
local farRoad: Model
local farSegments: { FarSegment } = {}
local recordSign: Model
local recordLabel: TextLabel

local MapStreamer = {}

local function createPart(parent: Instance, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.Position = position
	part.Color = color
	part.Parent = parent
	return part
end

-- Cartello con i metri, sul bordo destro all'inizio del modulo, rivolto verso chi arriva.
local function createSign(model: Model): ({ Part }, SurfaceGui, TextLabel)
	local x = ROAD_WIDTH_STUDS / 2 + 16
	local pole = createPart(model, Vector3.new(1.5, 10, 1), Vector3.new(x, 5, -1), SIGN_COLOR)
	local board = createPart(model, Vector3.new(26, 10, 1), Vector3.new(x, 15, -1), SIGN_COLOR)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = board

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = LIGHT_COLOR
	label.Parent = gui
	return { pole, board }, gui, label
end

-- Il modulo è ancora sull'origine; baseZ è dove il pezzo tocca terra.
local function createWindPart(part: Part, baseX: number, baseZ: number): WindPart
	local base = CFrame.new(baseX, 0, baseZ)
	return {
		part = part,
		base = base,
		offset = base:ToObjectSpace(part.CFrame),
		meter = -baseZ / RaceMath.STUDS_PER_METER,
		degrees = 0,
	}
end

-- Il modulo nasce sull'origine: inizia a Z = 0 e si estende verso -Z, come descritto in AGENTS.md.
local function createModule(parent: Instance): RoadModule
	local model = Instance.new("Model")
	model.Name = "RoadModule"
	model:SetAttribute("LengthStuds", MODULE_STUDS)

	local roadPart = createPart(
		model,
		Vector3.new(ROAD_WIDTH_STUDS, 1, MODULE_STUDS),
		Vector3.new(0, -0.5, -MODULE_STUDS / 2),
		ROAD_COLOR
	)
	local ground = createPart(
		model,
		Vector3.new(GROUND_WIDTH_STUDS, 1, MODULE_STUDS),
		Vector3.new(0, -1, -MODULE_STUDS / 2),
		LIGHT_COLOR
	)

	local coloredParts: { Part } = {}
	-- Dal bordo sinistro al destro: tra una corsia e l'altra c'è uno spartitraffico.
	for divider = 0, RaceConfig.LANE_COUNT do
		local x = divider * RaceConfig.LANE_WIDTH_STUDS - ROAD_WIDTH_STUDS / 2
		table.insert(
			coloredParts,
			createPart(
				model,
				Vector3.new(1, 0.8, MODULE_STUDS),
				Vector3.new(x, 0.4, -MODULE_STUDS / 2),
				LIGHT_COLOR
			)
		)
		for block = 1, BLOCKS_PER_MODULE do
			local z = -(block - 0.5) * MODULE_STUDS / BLOCKS_PER_MODULE
			createPart(model, Vector3.new(1.4, 1.2, 10), Vector3.new(x, 0.6, z), LIGHT_COLOR)
		end
	end
	local windParts: { WindPart } = {}
	for post = 1, POSTS_PER_MODULE do
		local z = -(post - 0.5) * MODULE_STUDS / POSTS_PER_MODULE
		for _, side in { -1, 1 } do
			local position = Vector3.new(side * (ROAD_WIDTH_STUDS / 2 + 4), 6, z)
			local part = createPart(model, Vector3.new(1, 12, 1), position, LIGHT_COLOR)
			table.insert(coloredParts, part)
			table.insert(windParts, createWindPart(part, position.X, z))
		end
	end

	for _, part in coloredParts do
		part.Material = Enum.Material.Neon
	end

	local signParts, signGui, signLabel = createSign(model)
	for _, part in signParts do
		table.insert(windParts, createWindPart(part, part.Position.X, part.Position.Z))
	end
	model.WorldPivot = CFrame.identity
	model.Parent = parent
	return {
		index = nil,
		model = model,
		road = roadPart,
		ground = ground,
		coloredParts = coloredParts,
		signParts = signParts,
		windParts = windParts,
		signGui = signGui,
		signLabel = signLabel,
	}
end

-- Arco luminoso su tutta la strada. Nasce sull'origine, come i moduli.
local function createRecordSign()
	recordSign = Instance.new("Model")
	recordSign.Name = "RecordSign"
	local width = ROAD_WIDTH_STUDS + 4
	local top = RECORD_BOARD_BOTTOM + RECORD_BOARD_HEIGHT
	local neonParts = {
		createPart(recordSign, Vector3.new(width, 0.1, 3), Vector3.new(0, 0.07, 0), RECORD_COLOR),
		createPart(recordSign, Vector3.new(width, 1, 2), Vector3.new(0, top, 0), RECORD_COLOR),
		createPart(
			recordSign,
			Vector3.new(width, 1, 2),
			Vector3.new(0, RECORD_BOARD_BOTTOM, 0),
			RECORD_COLOR
		),
	}
	for _, side in { -1, 1 } do
		local position = Vector3.new(side * width / 2, top / 2, 0)
		table.insert(
			neonParts,
			createPart(recordSign, Vector3.new(2, top + 1, 2), position, RECORD_COLOR)
		)
	end
	for _, part in neonParts do
		part.Material = Enum.Material.Neon
	end

	local board = createPart(
		recordSign,
		Vector3.new(width, RECORD_BOARD_HEIGHT, 1),
		Vector3.new(0, RECORD_BOARD_BOTTOM + RECORD_BOARD_HEIGHT / 2, 0),
		SIGN_COLOR
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 10
	gui.LightInfluence = 0
	gui.MaxDistance = RECORD_VISIBLE_STUDS
	gui.Parent = board

	recordLabel = Instance.new("TextLabel")
	recordLabel.Size = UDim2.fromScale(1, 1)
	recordLabel.BackgroundTransparency = 1
	recordLabel.Font = Enum.Font.FredokaOne
	recordLabel.TextScaled = true
	recordLabel.TextColor3 = RECORD_COLOR
	recordLabel.Parent = gui
	recordSign.WorldPivot = CFrame.identity
end

-- Piega un pezzo in avanti e verso l'esterno, come se l'auto lo spingesse.
local function bendPart(roadModule: RoadModule, windPart: WindPart, degrees: number)
	if windPart.degrees == degrees then
		return
	end
	windPart.degrees = degrees
	local radians = math.rad(degrees)
	windPart.part.CFrame = roadModule.model:GetPivot()
		* windPart.base
		* CFrame.Angles(-radians, 0, -math.sign(windPart.base.X) * radians * 0.6)
		* windPart.offset
end

local function placeModule(roadModule: RoadModule, index: number)
	if roadModule.index then
		ZoneScenery.hide(roadModule.index)
	end
	roadModule.index = index
	local startMeter = index * ZoneConfig.MODULE_LENGTH
	roadModule.model:PivotTo(CFrame.new(0, 0, RaceMath.getRoadZ(startMeter)))
	-- Un modulo ripreso da dietro può avere ancora i pali piegati.
	for _, windPart in roadModule.windParts do
		bendPart(roadModule, windPart, 0)
	end

	local look = ZoneConfig.getZoneAt(startMeter).look
	roadModule.road.Color = Color3.fromHex(look.roadHex)
	roadModule.ground.Color = Color3.fromHex(look.groundHex)
	local dividerColor = Color3.fromHex(look.lineHex)
	for _, part in roadModule.coloredParts do
		part.Color = dividerColor
	end

	-- Niente cartelli prima del via, oltre la fine della strada e dove i metri li dice un portale o un arco.
	local hasSign = startMeter > 0
		and startMeter <= ZoneConfig.ROAD_LENGTH
		and not ZoneConfig.hasLandmark(startMeter)
	for _, part in roadModule.signParts do
		part.Transparency = if hasSign then 0 else 1
	end
	roadModule.signGui.Enabled = hasSign
	roadModule.signLabel.Text = Texts.formatDistance(startMeter)
	ZoneScenery.show(index)
end

-- Va chiamata a ogni fotogramma con la posizione dell'auto. Regge anche un salto qualsiasi, per
-- esempio il ritorno al via: ogni modulo ha il suo posto fisso nel giro. Restituisce la zona in cui si è
-- appena entrati attraversando un portale, altrimenti nil. speed, in metri al secondo, è quanto vento fa
-- l'auto.
function MapStreamer.update(distance: number, speed: number?): Types.ZoneData?
	local firstIndex = math.floor(distance / ZoneConfig.MODULE_LENGTH) - MODULES_BEHIND
	for index = firstIndex, firstIndex + MODULE_COUNT - 1 do
		local roadModule = roadModules[index % MODULE_COUNT + 1]
		if roadModule.index ~= index then
			placeModule(roadModule, index)
		end
	end
	local rush = if GuiService.ReducedMotionEnabled then 0 else FeedbackMath.getRush(speed or 0)
	-- Il modulo dietro, quello dell'auto e il successivo: più lontano il vento non arriva.
	for index = firstIndex, firstIndex + MODULES_BEHIND + 1 do
		local roadModule = roadModules[index % MODULE_COUNT + 1]
		for _, windPart in roadModule.windParts do
			local metersAhead = index * ZoneConfig.MODULE_LENGTH + windPart.meter - distance
			bendPart(roadModule, windPart, SpectacleMotion.getWindDegrees(metersAhead, rush))
		end
	end
	ZoneScenery.setDistance(distance)
	RoadLandmarks.update(
		distance,
		firstIndex * ZoneConfig.MODULE_LENGTH,
		(firstIndex + MODULE_COUNT - 1) * ZoneConfig.MODULE_LENGTH
	)

	local step: ZoneTransition.Step = "Reset"
	local state = transition
	if state then
		step = ZoneTransition.advance(state, distance)
	else
		transition = ZoneTransition.new(distance)
	end
	if step == "None" then
		return nil
	end
	local zone = ZoneConfig.getZoneAt(distance)
	ZoneAtmosphere.setZone(zone, step == "Reset")
	ZoneScenery.preload(ZoneConfig.getZoneIndexAt(distance) + 1, MODULE_COUNT)
	return if step == "Enter" then zone else nil
end

-- Mette il cartello al record, in metri. Con 0 non c'è ancora un record e non c'è il cartello.
function MapStreamer.setRecord(distance: number)
	recordSign.Parent = if distance > 0 then workspace else nil
	recordSign:PivotTo(CFrame.new(0, 0, RaceMath.getRoadZ(distance)))
	recordLabel.Text = Texts.formatRecord(distance)
end

-- Mostra la strada semplice attorno a distance metri; nil la toglie.
function MapStreamer.setFarRoad(distance: number?)
	if not distance then
		farRoad.Parent = nil
		return
	end
	local segmentMeters = FAR_SEGMENT_STUDS / RaceMath.STUDS_PER_METER
	for index, segment in farSegments do
		local meter = distance + (index - FAR_SEGMENTS_EACH_WAY - 0.5) * segmentMeters
		local look = ZoneConfig.getZoneAt(meter).look
		local z = RaceMath.getRoadZ(meter)
		segment.road.Position = Vector3.new(0, -FAR_ROAD_DEPTH, z)
		segment.road.Color = Color3.fromHex(look.roadHex)
		segment.ground.Position = Vector3.new(0, -FAR_ROAD_DEPTH - 0.6, z)
		segment.ground.Color = Color3.fromHex(look.groundHex)
	end
	farRoad.Parent = workspace
end

local function createFarRoad()
	farRoad = Instance.new("Model")
	farRoad.Name = "FarRoad"
	for _ = 1, 2 * FAR_SEGMENTS_EACH_WAY do
		local roadSize = Vector3.new(ROAD_WIDTH_STUDS, 1, FAR_SEGMENT_STUDS)
		local groundSize = Vector3.new(GROUND_WIDTH_STUDS, 1, FAR_SEGMENT_STUDS)
		table.insert(farSegments, {
			road = createPart(farRoad, roadSize, Vector3.zero, ROAD_COLOR),
			ground = createPart(farRoad, groundSize, Vector3.zero, LIGHT_COLOR),
		})
	end
end

function MapStreamer.init()
	createFarRoad()
	createRecordSign()
	road = Instance.new("Model")
	road.Name = "Road"
	for _ = 1, MODULE_COUNT do
		table.insert(roadModules, createModule(road))
	end

	local startLine = createPart(
		road,
		Vector3.new(ROAD_WIDTH_STUDS, 0.1, 2),
		Vector3.new(0, 0.06, RaceMath.getRoadZ(0) - 7),
		Color3.fromRGB(255, 255, 255)
	)
	startLine.Name = "StartLine"
end

function MapStreamer.start()
	MapStreamer.update(0)
	road.Parent = workspace
end

return MapStreamer

--!strict
-- I portali tra una zona e l'altra e gli archi nei punti importanti. Si creano tutti all'avvio e poi
-- compaiono e spariscono e basta: passandoci non nasce niente, quindi niente scatti.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PortalShape = require(ReplicatedStorage.Shared.PortalShape)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

-- Si leggono appena compaiono, oltre i moduli visibili.
local SIGN_VISIBLE_STUDS = 5000
-- Le scritte non superano i 100 punti: con meno punti per stud riempiono il cartello.
local SIGN_PIXELS_PER_STUD = 7
local BOARD_COLOR = Color3.fromRGB(25, 25, 32)
-- Da lontano il velo colora la zona nuova; da vicino si apre, così chi si ferma lì dietro ci vede.
local VEIL_FAR_TRANSPARENCY = 0.78
local VEIL_NEAR_TRANSPARENCY = 0.95
local VEIL_OPENING_METERS = 60

local ARCH_PILLAR_X = 40
local ARCH_BOARD_BOTTOM = 43
local ARCH_BOARD_HEIGHT = 14

type Landmark = {
	meter: number,
	model: Model,
	-- Solo nei portali.
	veil: Part?,
}

local folder: Folder
local landmarks: { Landmark } = {}

local RoadLandmarks = {}

local function createPart(
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	isNeon: boolean
): Part
	local part = Instance.new("Part")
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

-- Cartello con i metri, rivolto verso chi arriva.
local function createBoard(
	model: Model,
	origin: CFrame,
	size: Vector3,
	center: Vector3,
	textColor: Color3
)
	local meter = model:GetAttribute("Meter") :: number
	local board = createPart(model, size, origin * CFrame.new(center), BOARD_COLOR, false)
	local gui = UIElements.createSign(board, Enum.NormalId.Back, Texts.formatDistance(meter))
	gui.PixelsPerStud = SIGN_PIXELS_PER_STUD
	gui.MaxDistance = SIGN_VISIBLE_STUDS
	local label = gui:FindFirstChild("Text") :: TextLabel
	label.TextColor3 = textColor
end

local function createModel(name: string, meter: number): (Model, CFrame)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Meter", meter)
	return model, CFrame.new(0, 0, RaceMath.getRoadZ(meter))
end

local function createPortal(zone: Types.ZoneData, portal: Types.ZonePortal, meter: number): Landmark
	local model, origin = createModel(`{zone.id}Portal`, meter)
	local colors = {
		Frame = Color3.fromHex(portal.frameHex),
		Glow = Color3.fromHex(portal.glowHex),
		Ornament = Color3.fromHex(portal.ornamentHex),
		Veil = Color3.fromHex(portal.glowHex),
	}
	local veil: Part? = nil
	for _, piece in PortalShape.getPieces(portal) do
		local size = Vector3.new(piece.width, piece.height, piece.depth)
		local cframe = origin
			* CFrame.new(piece.x, piece.y, 0)
			* CFrame.Angles(0, 0, math.rad(piece.tiltDegrees))
		if piece.shape == "Disc" then
			-- L'asse di un cilindro è X: va girato verso chi arriva.
			size = Vector3.new(piece.depth, piece.height, piece.width)
			cframe *= CFrame.Angles(0, math.rad(90), 0)
		end
		local part = createPart(model, size, cframe, colors[piece.role], piece.role ~= "Frame")
		part.Name = piece.role
		if piece.shape == "Disc" then
			part.Shape = Enum.PartType.Cylinder
		elseif piece.shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		end
		if piece.role == "Veil" then
			veil = part
		end
	end
	local config = ZoneConfig.PORTAL
	createBoard(
		model,
		origin,
		Vector3.new(config.boardWidth, config.boardHeight, 1),
		Vector3.new(
			0,
			config.centerHeight + config.openingRadius + config.thickness / 2,
			config.depth / 2 + 1.5
		),
		colors.Glow
	)
	return { meter = meter, model = model, veil = veil }
end

local function createArch(meter: number): Landmark
	local model, origin = createModel("Arch", meter)
	local color = Color3.fromHex(ZoneConfig.getZoneAt(meter).look.lineHex)
	local top = ARCH_BOARD_BOTTOM + ARCH_BOARD_HEIGHT
	local width = ARCH_PILLAR_X * 2
	for _, side in { -1, 1 } do
		local position = CFrame.new(side * ARCH_PILLAR_X, top / 2, 0)
		createPart(model, Vector3.new(3, top, 3), origin * position, color, true)
	end
	for _, height in { ARCH_BOARD_BOTTOM, top } do
		local position = CFrame.new(0, height, 0)
		createPart(model, Vector3.new(width + 3, 1.5, 3), origin * position, color, true)
	end
	createBoard(
		model,
		origin,
		Vector3.new(width, ARCH_BOARD_HEIGHT, 1),
		Vector3.new(0, ARCH_BOARD_BOTTOM + ARCH_BOARD_HEIGHT / 2, 0),
		color
	)
	return { meter = meter, model = model }
end

-- Va chiamata a ogni fotogramma. Mostra ciò che sta tra firstMeter e lastMeter, il tratto di strada
-- costruito; distance è dove si trova l'auto.
function RoadLandmarks.update(distance: number, firstMeter: number, lastMeter: number)
	for _, landmark in landmarks do
		local isShown = landmark.meter >= firstMeter and landmark.meter <= lastMeter
		if isShown ~= (landmark.model.Parent ~= nil) then
			landmark.model.Parent = if isShown then folder else nil
		end
		local veil = landmark.veil
		if isShown and veil then
			local farness = math.clamp((landmark.meter - distance) / VEIL_OPENING_METERS, 0, 1)
			veil.Transparency = VEIL_NEAR_TRANSPARENCY
				+ (VEIL_FAR_TRANSPARENCY - VEIL_NEAR_TRANSPARENCY) * farness
		end
	end
end

-- Una copia del portale di una zona, con il pivot sull'asfalto al centro della strada. nil se non ce l'ha.
function RoadLandmarks.createPortalModel(zoneIndex: number): Model?
	local zone = ZoneConfig.ZONES[zoneIndex]
	if not zone.portal then
		return nil
	end
	local meter = ZoneConfig.getZoneStart(zoneIndex)
	local landmark = createPortal(zone, zone.portal, meter)
	landmark.model.WorldPivot = CFrame.new(0, 0, RaceMath.getRoadZ(meter))
	if landmark.veil then
		landmark.veil.Transparency = VEIL_NEAR_TRANSPARENCY
	end
	return landmark.model
end

function RoadLandmarks.init()
	folder = Instance.new("Folder")
	folder.Name = "Landmarks"
	folder.Parent = workspace
	for index, zone in ZoneConfig.ZONES do
		if zone.portal then
			table.insert(landmarks, createPortal(zone, zone.portal, ZoneConfig.getZoneStart(index)))
		end
	end
	for _, meter in ZoneConfig.ARCH_METERS do
		table.insert(landmarks, createArch(meter))
	end
end

return RoadLandmarks

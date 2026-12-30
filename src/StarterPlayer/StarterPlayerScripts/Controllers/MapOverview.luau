--!strict
-- La mappa intera in miniatura, lontano dalla strada: una striscia per zona, lunghe tutte uguali come
-- nella barra della mappa, con i portali. Una zona senza modello in Assets/MapLOD resta una striscia
-- del suo colore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.CameraConfig)
local RoadLandmarks = require(script.Parent.RoadLandmarks)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

-- Di lato: lungo Z la strada, allungandosi, ci passerebbe sopra.
local ORIGIN = CFrame.new(-6000, 0, 0)
local ZONE_STUDS = CameraConfig.MAP_ZONE_STUDS
-- Come le strisce di Assets/MapLOD: 1000 studs di terreno e 120 di strada.
local MODEL_SCALE = ZONE_STUDS / CameraConfig.MAP_MODEL_STUDS
local GROUND_WIDTH = 1000 * MODEL_SCALE
local ROAD_WIDTH = 120 * MODEL_SCALE
local PORTAL_SCALE = 0.4
-- Le strisce sono luminose, per avere lo stesso colore in ogni zona: piene abbaglierebbero.
local STRIP_DARKNESS = 0.5
local FLOOR_COLOR = Color3.fromRGB(20, 16, 42)
-- Il massimo per un blocco di Roblox.
local FLOOR_STUDS = 2048

local RECORD_COLOR = Color3.fromRGB(255, 200, 40)

local recordPart: Part
local recordGui: BillboardGui
local recordLabel: TextLabel

local MapOverview = {
	ORIGIN = ORIGIN.Position,
	LENGTH_STUDS = ZONE_STUDS * #ZoneConfig.ZONES,
}

local function createPart(
	parent: Instance,
	size: Vector3,
	position: Vector3,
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
	part.CFrame = ORIGIN * CFrame.new(position)
	part.Color = color
	part.Parent = parent
	return part
end

local function createStrip(parent: Instance, zone: Types.ZoneData, startZ: number)
	local model = ReplicatedStorage.Assets.MapLOD:FindFirstChild(zone.id)
	if model and model:IsA("Model") then
		local strip = model:Clone()
		strip:ScaleTo(MODEL_SCALE)
		strip:PivotTo(ORIGIN * CFrame.new(0, 0, startZ))
		strip.Parent = parent
		return
	end
	local z = startZ - ZONE_STUDS / 2
	createPart(
		parent,
		Vector3.new(GROUND_WIDTH, 0.4, ZONE_STUDS),
		Vector3.new(0, -0.2, z),
		Color3.fromHex(zone.colorHex):Lerp(Color3.new(), STRIP_DARKNESS),
		true
	)
	createPart(
		parent,
		Vector3.new(ROAD_WIDTH, 0.4, ZONE_STUDS),
		Vector3.new(0, 0, z),
		Color3.fromHex(zone.look.roadHex),
		false
	)
end

-- Il segnalino del record, grande uguale a ogni distanza.
local function createRecordTag(parent: Instance)
	recordPart = createPart(parent, Vector3.one, Vector3.zero, RECORD_COLOR, true)
	recordGui = Instance.new("BillboardGui")
	recordGui.AlwaysOnTop = true
	recordGui.LightInfluence = 0
	recordGui.Size = UDim2.fromOffset(170, 26)
	recordGui.SizeOffset = Vector2.new(0, 1)
	recordGui.Enabled = false
	recordGui.Parent = recordPart
	recordLabel = UIElements.createLabel(recordGui, "Record", UDim2.new(), UDim2.fromScale(1, 1))
	recordLabel.TextColor3 = RECORD_COLOR
end

-- Mostra il record sulla mappa, in metri; con 0 lo nasconde.
function MapOverview.showRecord(distance: number)
	recordGui.Enabled = distance > 0
	if distance > 0 then
		local z = -ZoneConfig.getMapPosition(distance) * MapOverview.LENGTH_STUDS
		recordPart.CFrame = ORIGIN * CFrame.new(0, 1, z)
		recordLabel.Text = Texts.formatRecord(distance)
	end
end

function MapOverview.start()
	local map = Instance.new("Model")
	map.Name = "MapOverview"
	createRecordTag(map)
	createPart(
		map,
		Vector3.new(FLOOR_STUDS, 1, FLOOR_STUDS),
		Vector3.new(0, -2, -MapOverview.LENGTH_STUDS / 2),
		FLOOR_COLOR,
		false
	)
	for index, zone in ZoneConfig.ZONES do
		local startZ = -(index - 1) * ZONE_STUDS
		createStrip(map, zone, startZ)
		local portal = RoadLandmarks.createPortalModel(index)
		if portal then
			portal:ScaleTo(PORTAL_SCALE)
			portal:PivotTo(ORIGIN * CFrame.new(0, 0, startZ))
			portal.Parent = map
		end
	end
	map.Parent = workspace
end

return MapOverview

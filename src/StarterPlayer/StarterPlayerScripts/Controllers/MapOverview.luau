--!strict
-- La mappa intera in miniatura, lontano dalla strada: una striscia per zona, lunghe tutte uguali come
-- nella barra della mappa, con i portali. Una zona senza modello in Assets/MapLOD resta una striscia
-- del suo colore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.CameraConfig)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RoadLandmarks = require(script.Parent.RoadLandmarks)
local Types = require(ReplicatedStorage.Shared.Types)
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
)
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

-- Il punto della mappa a distance metri. laneX, in studs, è la corsia sulla strada vera.
function MapOverview.getPosition(distance: number, laneX: number): Vector3
	local roadWidth = RaceConfig.LANE_COUNT * RaceConfig.LANE_WIDTH_STUDS
	return ORIGIN.Position
		+ Vector3.new(
			laneX / roadWidth * ROAD_WIDTH,
			1,
			-ZoneConfig.getMapPosition(distance) * MapOverview.LENGTH_STUDS
		)
end

function MapOverview.start()
	local map = Instance.new("Model")
	map.Name = "MapOverview"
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

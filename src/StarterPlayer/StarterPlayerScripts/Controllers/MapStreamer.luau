--!strict
-- Strada grigia di prova, creata una volta sola. I moduli riutilizzati arrivano col punto 1.4.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)

local SEGMENT_METERS = 100
local DASH_SPACING_METERS = 10
local POST_SPACING_METERS = 50
-- Strada in più prima del via e dopo la fine, per non vederne il bordo.
local MARGIN_METERS = 200

local ROAD_WIDTH_STUDS = 30
local GROUND_WIDTH_STUDS = 1000

local MapStreamer = {}

local function createPart(parent: Instance, size: Vector3, position: Vector3, color: Color3)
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
end

-- Crea la strada e la restituisce: per toglierla basta distruggerla.
function MapStreamer.createRoad(): Model
	local road = Instance.new("Model")
	road.Name = "Road"

	local firstMeter = -MARGIN_METERS
	local lastMeter = RaceConfig.ROAD_LENGTH + MARGIN_METERS

	local segmentStuds = SEGMENT_METERS * RaceMath.STUDS_PER_METER
	for meter = firstMeter, lastMeter - SEGMENT_METERS, SEGMENT_METERS do
		local centerZ = RaceMath.getRoadZ(meter + SEGMENT_METERS / 2)
		createPart(
			road,
			Vector3.new(ROAD_WIDTH_STUDS, 1, segmentStuds),
			Vector3.new(0, -0.5, centerZ),
			Color3.fromRGB(80, 80, 85)
		)
		createPart(
			road,
			Vector3.new(GROUND_WIDTH_STUDS, 1, segmentStuds),
			Vector3.new(0, -1, centerZ),
			Color3.fromRGB(125, 125, 130)
		)
	end

	-- Strisce e paletti servono a percepire la velocità su una strada tutta grigia.
	for meter = firstMeter, lastMeter, DASH_SPACING_METERS do
		for _, side in { -1, 1 } do
			createPart(
				road,
				Vector3.new(0.6, 0.1, 10),
				Vector3.new(side * 6, 0.05, RaceMath.getRoadZ(meter)),
				Color3.fromRGB(220, 220, 220)
			)
		end
	end
	for meter = firstMeter, lastMeter, POST_SPACING_METERS do
		for _, side in { -1, 1 } do
			createPart(
				road,
				Vector3.new(1, 12, 1),
				Vector3.new(side * (ROAD_WIDTH_STUDS / 2 + 3), 6, RaceMath.getRoadZ(meter)),
				Color3.fromRGB(170, 170, 175)
			)
		end
	end

	-- Linea di partenza.
	createPart(
		road,
		Vector3.new(ROAD_WIDTH_STUDS, 0.1, 2),
		Vector3.new(0, 0.06, RaceMath.getRoadZ(0) - 7),
		Color3.fromRGB(255, 255, 255)
	)

	road.Parent = workspace
	return road
end

return MapStreamer

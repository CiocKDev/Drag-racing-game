--!strict
-- Lo sfondo lontano delle zone che ne hanno uno (horizon in ZoneConfig): pochi tratti lunghi e larghissimi,
-- da Assets/ZoneHorizons, e il traguardo in fondo alla strada, visibile da tutta la zona.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HorizonMath = require(ReplicatedStorage.Shared.HorizonMath)
local ModelMover = require(script.Parent.ModelMover)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)
local ZoneScenery = require(script.Parent.ZoneScenery)

-- Nel modello del traguardo, la parte che nell'ultimo modulo di strada c'è già davvero.
local GOAL_COPY_NAME = "GoalCopy"

type Chunk = {
	-- Dov'è stato messo l'ultima volta.
	z: number?,
	sunkStuds: number,
	model: Model,
	mover: ModelMover.Mover,
	animatedElements: { ZoneScenery.AnimatedElement },
}

type Horizon = {
	-- Un tratto per posto: ogni modello torna davanti quando l'auto lo ha superato.
	chunks: { Chunk },
	goal: Model,
	goalMover: ModelMover.Mover,
	goalCopy: Instance?,
}

local folder: Folder
-- Per numero della zona. Si creano una volta sola.
local horizons: { [number]: Horizon } = {}
local shownZoneIndex: number? = nil

local ZoneHorizon = {}

local function cloneModel(name: string): Model?
	local template = ReplicatedStorage.Assets.ZoneHorizons:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		warn(`Manca il modello {name} in Assets/ZoneHorizons`)
		return nil
	end
	return template:Clone()
end

local function createHorizon(config: Types.ZoneHorizon): Horizon?
	local goal = cloneModel(config.goal)
	if not goal then
		return nil
	end
	local chunks: { Chunk } = {}
	for place = 1, HorizonMath.CHUNK_COUNT do
		local model = cloneModel(config.modules[(place - 1) % #config.modules + 1])
		if not model then
			return nil
		end
		local animatedElements = ZoneScenery.collectAnimated(model)
		table.insert(chunks, {
			z = nil,
			sunkStuds = 0,
			model = model,
			mover = ModelMover.create(model),
			animatedElements = animatedElements,
		})
	end
	return {
		chunks = chunks,
		goal = goal,
		goalMover = ModelMover.create(goal),
		goalCopy = goal:FindFirstChild(GOAL_COPY_NAME),
	}
end

local function hide()
	local horizon = shownZoneIndex and horizons[shownZoneIndex]
	shownZoneIndex = nil
	if not horizon then
		return
	end
	for _, chunk in horizon.chunks do
		chunk.z = nil
		chunk.model.Parent = nil
	end
	horizon.goal.Parent = nil
end

-- startMeter è dove, sulla strada, inizia adesso il paesaggio della zona.
local function placeChunks(horizon: Horizon, startMeter: number, landscapeMeter: number)
	local firstIndex = HorizonMath.getChunkIndex(landscapeMeter)
	for index = firstIndex, firstIndex + HorizonMath.CHUNK_COUNT - 1 do
		local chunk = horizon.chunks[index % HorizonMath.CHUNK_COUNT + 1]
		local chunkMeter = HorizonMath.getChunkStart(index)
		local sunkStuds = HorizonMath.getSunkStuds(chunkMeter - landscapeMeter)
		local z = RaceMath.getRoadZ(startMeter + chunkMeter)
		if chunk.z ~= z or chunk.sunkStuds ~= sunkStuds then
			chunk.z = z
			chunk.sunkStuds = sunkStuds
			chunk.model.Parent = folder
			ModelMover.moveTo(chunk.mover, CFrame.new(0, -sunkStuds, z))
		end
	end
end

-- Va chiamata a ogni fotogramma. landscapeStart è dove, sulla strada, inizia adesso il paesaggio della
-- zona; lastMeter è dove inizia l'ultimo modulo di strada costruito.
function ZoneHorizon.update(distance: number, landscapeStart: number, lastMeter: number)
	local zoneIndex = ZoneConfig.getZoneIndexAt(distance)
	local config = ZoneConfig.ZONES[zoneIndex].horizon
	if shownZoneIndex and shownZoneIndex ~= zoneIndex then
		hide()
	end
	if not config then
		return
	end
	local horizon = horizons[zoneIndex]
	if not horizon then
		return
	end
	shownZoneIndex = zoneIndex
	placeChunks(horizon, landscapeStart, distance - landscapeStart)

	local goalMeter = ZoneConfig.LAST_STOP_METER
	local realStuds = (goalMeter - distance) * RaceMath.STUDS_PER_METER
	local farthestStuds = (goalMeter - ZoneConfig.getZoneStart(zoneIndex))
		* RaceMath.STUDS_PER_METER
	local goalStuds = HorizonMath.getGoalStuds(realStuds, farthestStuds)
	horizon.goal.Parent = folder
	local goalCopy = horizon.goalCopy
	if goalCopy then
		goalCopy.Parent = if lastMeter >= goalMeter then nil else horizon.goal
	end
	ModelMover.moveTo(horizon.goalMover, CFrame.new(0, 0, RaceMath.getRoadZ(distance) - goalStuds))
end

local function animate()
	local horizon = shownZoneIndex and horizons[shownZoneIndex]
	if not horizon then
		return
	end
	local seconds = os.clock()
	for _, chunk in horizon.chunks do
		ZoneScenery.animateElements(chunk.animatedElements, chunk.model:GetPivot(), seconds)
	end
end

function ZoneHorizon.init()
	folder = Instance.new("Folder")
	folder.Name = "Horizon"
	folder.Parent = workspace
end

function ZoneHorizon.start()
	for zoneIndex, zone in ZoneConfig.ZONES do
		if zone.horizon then
			local horizon = createHorizon(zone.horizon)
			if horizon then
				horizons[zoneIndex] = horizon
			end
		end
	end
	RunService.PreRender:Connect(animate)
end

return ZoneHorizon

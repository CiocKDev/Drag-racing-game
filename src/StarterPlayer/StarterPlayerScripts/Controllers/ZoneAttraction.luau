--!strict
-- L'attrazione di ogni zona: un oggetto enorme, da Assets/ZoneAttractions, che si muove sopra la strada
-- quando arriva l'auto. I modelli si creano una volta sola; quando e come si muovono lo dice AttractionMath.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AttractionMath = require(ReplicatedStorage.Shared.AttractionMath)
local ModelMover = require(script.Parent.ModelMover)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local SoundController = require(script.Parent.SoundController)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

-- I pezzi con ShowAt compaiono in questa parte del movimento.
local SHOW_SHARE = 0.04

type Burst = { emitter: ParticleEmitter, moment: number, count: number }
type Trace = { part: BasePart, moment: number, transparency: number }

type Attraction = {
	config: Types.ZoneAttraction,
	model: Model,
	-- Ciò che sta fermo e ciò che si muove.
	base: ModelMover.Mover,
	mover: ModelMover.Mover,
	bursts: { Burst },
	traces: { Trace },
}

-- Quella che si sta muovendo adesso.
type Show = {
	zoneIndex: number,
	place: number,
	startedAt: number,
	lastProgress: number,
}

local folder: Folder
local attractions: { [number]: Attraction } = {}
local currentShow: Show? = nil

local ZoneAttraction = {}

local function createAttraction(zoneId: string, config: Types.ZoneAttraction): Attraction?
	local template = ReplicatedStorage.Assets.ZoneAttractions:FindFirstChild(zoneId)
	if not template or not template:IsA("Model") then
		warn(`Manca il modello {zoneId} in Assets/ZoneAttractions`)
		return nil
	end
	local model = template:Clone()
	local bursts: { Burst } = {}
	local traces: { Trace } = {}
	for _, instance in model:GetDescendants() do
		local burstAt = instance:GetAttribute("BurstAt") :: number?
		if burstAt and instance:IsA("ParticleEmitter") then
			table.insert(bursts, {
				emitter = instance,
				moment = burstAt,
				count = instance:GetAttribute("BurstCount") :: number,
			})
		end
		local showAt = instance:GetAttribute("ShowAt") :: number?
		if showAt and instance:IsA("BasePart") then
			table.insert(traces, {
				part = instance,
				moment = showAt,
				transparency = instance.Transparency,
			})
		end
	end
	local movingModel = model:FindFirstChild("Mover") :: Model
	return {
		config = config,
		model = model,
		base = ModelMover.create(model, movingModel),
		mover = ModelMover.create(movingModel),
		bursts = bursts,
		traces = traces,
	}
end

local function stop()
	local show = currentShow
	if show then
		currentShow = nil
		attractions[show.zoneIndex].model.Parent = nil
	end
end

local function getRealStuds(attraction: Attraction, show: Show, distance: number): number
	local meter = AttractionMath.getMeter(attraction.config, show.zoneIndex, show.place)
	return (meter - distance) * RaceMath.STUDS_PER_METER
end

local function startNext(zoneIndex: number, distance: number)
	local attraction = attractions[zoneIndex]
	local place = attraction and AttractionMath.getNextPlace(attraction.config, zoneIndex, distance)
	if not place then
		return
	end
	local show = { zoneIndex = zoneIndex, place = place, startedAt = os.clock(), lastProgress = -1 }
	if getRealStuds(attraction, show, distance) <= AttractionMath.REACH_STUDS then
		currentShow = show
	end
end

local function playMoment(attraction: Attraction, show: Show, progress: number, faded: number)
	for _, burst in attraction.bursts do
		if AttractionMath.hasReached(show.lastProgress, progress, burst.moment) then
			burst.emitter:Emit(burst.count)
		end
	end
	for _, moment in attraction.config.soundMoments do
		if AttractionMath.hasReached(show.lastProgress, progress, moment) then
			SoundController.playAttraction(attraction.config.sound)
		end
	end
	for _, trace in attraction.traces do
		local shown = math.clamp((progress - trace.moment) / SHOW_SHARE, 0, 1) * (1 - faded)
		trace.part.Transparency = 1 - (1 - trace.transparency) * shown
	end
	show.lastProgress = progress
end

-- Va chiamata a ogni fotogramma con la posizione dell'auto; nil se la strada non si vede.
function ZoneAttraction.update(distance: number?)
	if not distance then
		stop()
		return
	end
	local zoneIndex = ZoneConfig.getZoneIndexAt(distance)
	if currentShow and currentShow.zoneIndex ~= zoneIndex then
		stop()
	end
	if not currentShow then
		startNext(zoneIndex, distance)
	end
	local show = currentShow
	if not show then
		return
	end
	local attraction = attractions[show.zoneIndex]
	local realStuds = getRealStuds(attraction, show, distance)
	local seconds = os.clock() - show.startedAt
	local aheadStuds = AttractionMath.getAheadStuds(attraction.config, realStuds, seconds)
	-- Superata, oppure l'auto è tornata indietro di colpo.
	if
		aheadStuds < -AttractionMath.BEHIND_STUDS
		or realStuds > AttractionMath.REACH_STUDS * 1.5
	then
		stop()
		return
	end

	local origin = CFrame.new(0, 0, RaceMath.getRoadZ(distance) - aheadStuds)
	if show.place % 2 == 0 then
		-- Una volta da un lato e una dall'altro.
		origin *= CFrame.Angles(0, math.pi, 0)
	end
	attraction.model.Parent = folder
	ModelMover.moveTo(attraction.base, origin)
	local progress, faded = AttractionMath.getProgress(attraction.config, seconds)
	local pose = AttractionMath.getPose(attraction.config.motion, progress)
	ModelMover.moveTo(
		attraction.mover,
		origin
			* CFrame.new(pose.x, pose.y, pose.z)
			* CFrame.Angles(0, math.rad(pose.turnDegrees), 0)
			* CFrame.Angles(math.rad(pose.pitchDegrees), 0, 0)
	)
	playMoment(attraction, show, progress, faded)
end

function ZoneAttraction.init()
	folder = Instance.new("Folder")
	folder.Name = "Attractions"
	folder.Parent = workspace
end

function ZoneAttraction.start()
	local models: { Instance } = {}
	for zoneIndex, zone in ZoneConfig.ZONES do
		local attraction = zone.attraction and createAttraction(zone.id, zone.attraction)
		if attraction then
			attractions[zoneIndex] = attraction
			table.insert(models, attraction.model)
		end
	end
	-- Arriva all'improvviso e dura poco: le forme devono esserci già.
	ContentProvider:PreloadAsync(models)
end

return ZoneAttraction

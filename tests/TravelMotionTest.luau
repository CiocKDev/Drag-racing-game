-- Controlla il viaggio degli eventi molto rari: metri, cielo, mappa in miniatura e chi può guardarlo.

local CameraConfig = require("../src/ReplicatedStorage/Shared/CameraConfig")
local CameraMotion = require("../src/ReplicatedStorage/Shared/CameraMotion")
local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local LuckMotion = require("../src/ReplicatedStorage/Shared/LuckMotion")
local LuckSceneConfig = require("../src/ReplicatedStorage/Shared/LuckSceneConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local TravelMotion = require("../src/ReplicatedStorage/Shared/TravelMotion")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local FRAME_SECONDS = 1 / 60
local FIELD_OF_VIEW = 70
local TRAVELS = { "CrazyRocket", "CosmicPortal" }
local bestCar = CarConfig.CAR_LIST[#CarConfig.CAR_LIST]

-- Una corsa arrivata all'ultima marcia con quell'evento. isEarly: tutti i cambi il prima possibile.
local function createRun(car, eventId: string, isEarly: boolean)
	local event = LuckConfig.getEvent(eventId)
	local run = RaceMath.newRun(car, { rarity = 5, hasStarted = true, isBurned = false })
	local elapsed = 0
	while RaceMath.canShift(run) do
		elapsed += FRAME_SECONDS
		if isEarly then
			RaceMath.replayShift(run, elapsed, event.minRarity)
		else
			RaceMath.advance(run, elapsed)
		end
	end
	local result = {
		eventId = eventId,
		rarity = event.minRarity,
		distance = RaceMath.getEventDistance(
			event,
			car,
			event.minRarity,
			RaceMath.getRarityDistance(car, run.rarity),
			0.5
		),
	}
	RaceMath.applyLuck(run, result)
	return run, LuckMotion.getTimeline(run, result), result, elapsed
end

local function forEachTravel(check)
	local upgrades = { BaseSpeed = 4, StartSpeed = 4, ShiftSpeed = 4 }
	local cars = { CarConfig.CAR_LIST[1], bestCar, UpgradeConfig.getUpgradedCar(bestCar, upgrades) }
	for _, car in cars do
		for _, eventId in TRAVELS do
			for _, isEarly in { true, false } do
				local label = `{car.id}, {eventId}, presto {isEarly}`
				check(label, createRun(car, eventId, isEarly))
			end
		end
	end
end

return {
	["il viaggio sta tra il primo piano e l'arrivo, e c'è il tempo di preparare il dettaglio"] = function()
		forEachTravel(function(label, run, timeline)
			assert(timeline.normalSeconds <= timeline.travelStartSeconds, label)
			assert(timeline.finishSeconds == RaceMath.getFinishSeconds(run), label)
			-- Un modulo per fotogramma: 15 moduli anche a 15 FPS.
			local seconds = timeline.travelEndSeconds - timeline.travelStartSeconds
			assert(seconds >= 1.5, `{label}: viaggio di {seconds} s`)
		end)
	end,

	["l'auto non torna indietro, non salta e arriva ai metri del server"] = function()
		forEachTravel(function(label, run, timeline, result, startSeconds)
			local last = 0
			local landingDistance = nil
			for frame = math.ceil(startSeconds * 60), math.ceil(timeline.finishSeconds * 60) + 150 do
				local elapsed = frame / 60
				RaceMath.advance(run, elapsed)
				local distance = TravelMotion.getDistance(run, timeline, elapsed)
				assert(distance >= last - 0.001, `{label}: torna indietro a {elapsed}`)
				if not TravelMotion.isTravelling(timeline, elapsed) and last > 0 then
					-- Fuori dalla mappa mai più di mezzo modulo per fotogramma.
					local step = distance - last
					local wasTravelling =
						TravelMotion.isTravelling(timeline, elapsed - FRAME_SECONDS)
					assert(wasTravelling or step < 60, `{label}: salta di {step} a {elapsed}`)
				end
				if elapsed >= timeline.travelEndSeconds and not landingDistance then
					landingDistance = distance
				end
				last = distance
			end
			local official = TravelMotion.getDistance(run, timeline, timeline.finishSeconds)
			assert(math.abs(official - result.distance) < 1e-6, label)
			assert(landingDistance <= result.distance, label)
			-- I moduli preparati arrivano 13 posti più avanti dell'auto.
			local builtMeters = TravelMotion.getLandingDistance(timeline)
				+ 13 * ZoneConfig.MODULE_LENGTH
			assert(result.distance <= builtMeters, `{label}: arrivo senza dettaglio`)
			assert(math.abs(last - RaceMath.getVisualDistance(run, 60)) < 1800, label)
		end)
	end,

	["un attimo prima dell'arrivo ci si avvicina già ai metri del server"] = function()
		forEachTravel(function(label, run, timeline, result)
			local elapsed = timeline.finishSeconds - 0.001
			RaceMath.advance(run, elapsed)
			local distance = TravelMotion.getDistance(run, timeline, elapsed)
			assert(math.abs(distance - result.distance) < 5, `{label}: {distance}`)
		end)
	end,

	["senza viaggio non cambia niente"] = function()
		local run, timeline = createRun(bestCar, "MegaNitro", false)
		assert(not TravelMotion.hasTravel(timeline) and not TravelMotion.hasTravel(nil))
		for step = 0, 200 do
			local elapsed = step / 10
			RaceMath.advance(run, elapsed)
			assert(
				TravelMotion.getDistance(run, timeline, elapsed)
					== RaceMath.getVisualDistance(run, elapsed)
			)
			assert(not TravelMotion.isTravelling(timeline, elapsed))
			assert(TravelMotion.getTravelShare(timeline, elapsed) == 0)
			assert(TravelMotion.getSkyShare(timeline, elapsed) == 0)
			assert(not TravelMotion.isMusicStopped(timeline, elapsed))
			assert(TravelMotion.getRiseShare(timeline, elapsed) == 0)
			assert(TravelMotion.getRocketPose(timeline, elapsed) == nil)
			assert(TravelMotion.getPortalPose(timeline, elapsed) == 0)
			for _, value in TravelMotion.getCarPose(timeline, elapsed) do
				assert(value == 0)
			end
		end
	end,

	["il cielo cambia e la musica tace nella suspense, poi torna tutto normale"] = function()
		forEachTravel(function(label, _, timeline)
			assert(TravelMotion.getSkyShare(timeline, timeline.shiftSeconds) == 0, label)
			assert(not TravelMotion.isMusicStopped(timeline, timeline.shiftSeconds), label)
			local late = timeline.landSeconds - 0.3
			assert(TravelMotion.getSkyShare(timeline, late) > 0.5, label)
			assert(TravelMotion.isMusicStopped(timeline, late), label)
			assert(TravelMotion.getSkyShare(timeline, timeline.travelStartSeconds) == 1, label)
			assert(not TravelMotion.isMusicStopped(timeline, timeline.travelEndSeconds), label)
			assert(TravelMotion.getSkyShare(timeline, timeline.finishSeconds) == 0, label)
			assert(TravelMotion.getRiseShare(timeline, timeline.finishSeconds) == 0, label)
			assert(TravelMotion.getRiseShare(timeline, timeline.travelStartSeconds) == 1, label)
		end)
	end,

	["l'auto torna a terra e il razzo la raggiunge prima del viaggio"] = function()
		forEachTravel(function(label, _, timeline)
			local last = TravelMotion.getCarPose(timeline, timeline.travelEndSeconds)
			for frame = 1, 90 do
				local pose =
					TravelMotion.getCarPose(timeline, timeline.travelEndSeconds + frame / 60)
				assert(pose.height >= 0, `{label}: sotto l'asfalto`)
				assert(math.abs(pose.height - last.height) < 7, `{label}: scatto`)
				last = pose
			end
			assert(last.height == 0 and last.rollDegrees == 0 and last.turnDegrees == 0, label)
			local height, z = TravelMotion.getRocketPose(timeline, timeline.travelStartSeconds)
			if timeline.look == "Rocket" then
				assert(height == 0 and z == 0, label)
				assert(TravelMotion.getRocketPose(timeline, timeline.finishSeconds) == nil, label)
			else
				assert(height == nil, label)
				local openness, ahead =
					TravelMotion.getPortalPose(timeline, timeline.travelStartSeconds - 0.001)
				assert(openness == 1 and math.abs(ahead) < 1, label)
				assert(TravelMotion.getPortalPose(timeline, timeline.finishSeconds) < 0.001, label)
			end
		end)
	end,

	["la mappa segue la strada, dalla prima all'ultima zona"] = function()
		local half = TravelMotion.getMapLength() / 2
		assert(TravelMotion.getMapX(0) == -half)
		assert(math.abs(TravelMotion.getMapX(ZoneConfig.ROAD_LENGTH) - half) < 0.001)
		local last = -math.huge
		for step = 0, 1000 do
			local x = TravelMotion.getMapX(ZoneConfig.ROAD_LENGTH * step / 1000)
			assert(x >= last)
			last = x
		end
		for index in ZoneConfig.ZONES do
			local start = ZoneConfig.getZoneStart(index)
			assert(math.abs(TravelMotion.getMapX(start) - TravelMotion.getMapZoneX(index)) < 0.001)
		end
	end,

	["l'auto in miniatura parte e arriva a terra nei punti giusti"] = function()
		for _, look in { "Rocket", "Portal" } do
			for _, toX in { -300, 0, 380 } do
				local first = TravelMotion.getToyPose(look, 0, -380, toX)
				local final = TravelMotion.getToyPose(look, 1, -380, toX)
				assert(first.x == -380 and math.abs(final.x - toX) < 0.001, look)
				assert(first.height < 0.001 and final.height < 0.001, look)
				assert(not first.isHidden and not final.isHidden, look)
				local touches, wasLow = 0, true
				for step = 0, 600 do
					local pose = TravelMotion.getToyPose(look, step / 600, -380, toX)
					assert(pose.height >= -0.001)
					local isLow = pose.height < 12
					touches += if isLow and not wasLow then 1 else 0
					wasLow = isLow
				end
				assert(look == "Portal" or touches >= LuckSceneConfig.MAP_MIN_HOPS, look)
			end
		end
	end,

	["durante il viaggio si vede tutta la mappa, su ogni schermo"] = function()
		local half = TravelMotion.getMapLength() / 2
		for _, aspect in { 4 / 3, 16 / 9, 844 / 390 } do
			local shot = TravelMotion.getMapShot(1.2, 2.3, -200, aspect, FIELD_OF_VIEW)
			local forwardY, forwardZ = shot.lookY - shot.y, shot.lookZ - shot.z
			local length = math.sqrt(forwardY ^ 2 + forwardZ ^ 2)
			forwardY, forwardZ = forwardY / length, forwardZ / length
			for _, x in { -half, half } do
				for _, y in { 0, LuckSceneConfig.MAP_ARC_STUDS } do
					local depth = (y - shot.y) * forwardY + (0 - shot.z) * forwardZ
					local up = (y - shot.y) * -forwardZ + (0 - shot.z) * forwardY
					local limit = math.tan(math.rad(FIELD_OF_VIEW / 2))
					assert(depth > 0 and math.abs(x - shot.x) / depth < limit * aspect, `{aspect}`)
					assert(math.abs(up) / depth < limit, `{aspect}: fuori in verticale`)
				end
			end
		end
	end,

	["la telecamera della mappa parte e finisce vicino all'auto"] = function()
		for _, seconds in { 0, 2.3 } do
			local shot = TravelMotion.getMapShot(seconds, 2.3, 100, 16 / 9, FIELD_OF_VIEW)
			assert(math.abs(shot.x - 100 - CameraConfig.MAP.x) < 0.01)
			assert(math.abs(shot.z - CameraConfig.MAP.z) < 0.01)
		end
		local risen = CameraMotion.mix(CameraConfig.CHASE, CameraConfig.RISE, 1)
		assert(risen.y > 100)
	end,

	["il vortice del portale sta dentro il bordo"] = function()
		for index = 1, TravelMotion.getPortalPieceCount() do
			local x, y, _, hue, scale = TravelMotion.getPortalPiece(index, 3.7)
			local radius = math.sqrt(x ^ 2 + y ^ 2)
			assert(radius <= 1.0001 and hue >= 0 and hue < 1 and scale > 0 and scale <= 1)
			assert(index > LuckSceneConfig.PORTAL_RING_PIECES or radius > 0.999)
		end
	end,

	["un avversario si guarda solo quando la propria corsa non chiede più niente"] = function()
		local run, timeline, _, startSeconds = createRun(bestCar, "Tailwind", false)
		assert(not TravelMotion.canWatchOther(nil, nil, 5))
		assert(not TravelMotion.canWatchOther(run, nil, 5), "si può ancora cambiare")
		assert(not TravelMotion.canWatchOther(run, timeline, startSeconds))
		assert(not TravelMotion.canWatchOther(run, timeline, timeline.sceneEndSeconds - 0.1))
		assert(TravelMotion.canWatchOther(run, timeline, timeline.sceneEndSeconds + 1))
		-- Senza risposta del server il proprio numero gira ancora.
		assert(not TravelMotion.canWatchOther(run, LuckMotion.getTimeline(run, nil), 14))
		local stopped = RaceMath.newRun(bestCar, RaceMath.getMissedStart())
		assert(TravelMotion.canWatchOther(stopped, nil, 1))

		assert(not TravelMotion.isWorthWatching(timeline, timeline.sceneStartSeconds, false))
		local _, travel = createRun(bestCar, "CosmicPortal", false)
		assert(TravelMotion.isWorthWatching(travel, travel.sceneStartSeconds, false))
		assert(TravelMotion.isWorthWatching(travel, travel.travelStartSeconds, false))
		assert(not TravelMotion.isWorthWatching(travel, travel.travelEndSeconds - 0.9, false))
		assert(TravelMotion.isWorthWatching(travel, travel.finishSeconds, true))
		assert(not TravelMotion.isWorthWatching(travel, travel.finishSeconds + 1.1, true))
		assert(RaceConfig.BRAKE_SECONDS > LuckSceneConfig.WATCH_AFTER_SECONDS)
	end,
}

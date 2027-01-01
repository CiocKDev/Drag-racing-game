-- Controlla il viaggio degli eventi molto rari: metri, cielo, pose, tunnel e chi può guardarlo.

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
					-- Fuori dall'inseguimento mai più di mezzo modulo per fotogramma.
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
			assert(TravelMotion.getBounceCount(timeline, elapsed) == 0)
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

	["l'inseguimento dura abbastanza e può finire oltre i 15 secondi"] = function()
		forEachTravel(function(label, _, timeline)
			assert(timeline.travelEndSeconds - timeline.travelStartSeconds >= 5, label)
			local run, late = createRun(CarConfig.CAR_LIST[1], "CosmicPortal", false)
			assert(late.finishSeconds > RaceConfig.DURATION_SECONDS + 5)
			assert(RaceMath.getFinishSeconds(run) == late.finishSeconds)
		end)
	end,

	["durante l'inseguimento l'auto si muove senza scatti, sopra l'asfalto e dentro l'inquadratura"] = function()
		forEachTravel(function(label, _, timeline)
			local last = TravelMotion.getCarPose(timeline, timeline.travelStartSeconds)
			local first = math.ceil(timeline.travelStartSeconds * 60)
			for frame = first, math.floor(timeline.travelEndSeconds * 60) - 1 do
				local pose = TravelMotion.getCarPose(timeline, frame / 60)
				local where = `{label} a {frame / 60}`
				assert(pose.lift == last.lift, where)
				assert(math.abs(pose.height - last.height) < 4, `{where}: scatto in alto`)
				assert(math.abs(pose.side - last.side) < 4, `{where}: scatto di lato`)
				last = pose
				-- Gli angoli dell'auto: mezza larghezza e mezza lunghezza.
				local dip = math.abs(3.2 * math.sin(math.rad(pose.rollDegrees)))
					+ math.abs(7 * math.sin(math.rad(pose.noseDegrees)))
				if timeline.look == "Rocket" then
					assert(pose.height - dip > -0.7, `{where}: entra nell'asfalto di {dip}`)
				end
				local shot = CameraMotion.followPose(CameraConfig.CHASE, pose)
				local lookX, lookY, lookZ =
					shot.lookX - shot.x, shot.lookY - shot.y, shot.lookZ - shot.z
				local carX, carY, carZ =
					pose.side - shot.x, pose.lift + pose.height + 2 - shot.y, -shot.z
				local cosine = (lookX * carX + lookY * carY + lookZ * carZ)
					/ math.sqrt(lookX ^ 2 + lookY ^ 2 + lookZ ^ 2)
					/ math.sqrt(carX ^ 2 + carY ^ 2 + carZ ^ 2)
				-- Metà del campo visivo in verticale, con un margine.
				assert(cosine > math.cos(math.rad(28)), `{where}: fuori dall'inquadratura`)
				if timeline.look == "Portal" then
					local up = LuckSceneConfig.TUNNEL_LIFT_STUDS + LuckSceneConfig.TUNNEL_RADIUS
					local radius = math.sqrt(shot.x ^ 2 + (shot.y - up) ^ 2)
					assert(radius < LuckSceneConfig.TUNNEL_RADIUS * 0.6, `{where}: telecamera`)
				end
			end
		end)
	end,

	["il razzo fa rimbalzare l'auto, e ogni rimbalzo è a terra"] = function()
		local _, timeline = createRun(bestCar, "CrazyRocket", false)
		local count = TravelMotion.getBounceCount(timeline, timeline.travelStartSeconds)
		assert(count == 0)
		for frame = math.ceil(timeline.travelStartSeconds * 600), math.ceil(timeline.finishSeconds * 600) do
			local newCount = TravelMotion.getBounceCount(timeline, frame / 600)
			assert(newCount == count or newCount == count + 1)
			if newCount > count then
				local pose = TravelMotion.getCarPose(timeline, frame / 600)
				assert(pose.height < 1, `rimbalzo {newCount} a {pose.height} studs`)
			end
			count = newCount
		end
		assert(count == LuckSceneConfig.ROCKET_HOPS + 2)
	end,

	["nel tunnel i pianeti sfiorano l'auto e niente ricomincia davanti agli occhi"] = function()
		local _, timeline = createRun(bestCar, "CosmicPortal", false)
		local travelSeconds = timeline.travelEndSeconds - timeline.travelStartSeconds
		local radius = LuckSceneConfig.TUNNEL_RADIUS
		local passed = 0
		for frame = 0, math.floor(travelSeconds * 60) - 1 do
			local seconds = frame / 60
			local pose = TravelMotion.getCarPose(timeline, timeline.travelStartSeconds + seconds)
			for index = 1, LuckSceneConfig.TUNNEL_PLANET_COUNT do
				local degrees, share, size, z =
					TravelMotion.getTunnelPlanet(index, seconds, travelSeconds)
				assert(z < 200 and z > -LuckSceneConfig.TUNNEL_LENGTH)
				if math.abs(z) < 8 then
					passed += 1
					local x = radius * share * math.sin(math.rad(degrees))
					local y = radius * (1 - share * math.cos(math.rad(degrees)))
					local gap = math.sqrt((x - pose.side) ^ 2 + (y - pose.height) ^ 2)
					assert(gap > radius * size + 6, `pianeta {index}: a {gap} studs`)
				end
			end
			for index = 1, LuckSceneConfig.TUNNEL_RING_COUNT do
				local z = TravelMotion.getTunnelRing(index, seconds)
				-- La telecamera sta 24 studs dietro: chi ricomincia è già passato.
				assert(
					z <= LuckSceneConfig.TUNNEL_RING_GAP and LuckSceneConfig.TUNNEL_RING_GAP > 24
				)
			end
		end
		assert(passed > 5)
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

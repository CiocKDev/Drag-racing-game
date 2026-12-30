-- Controlla il momento fortuna che si vede: rallentatore, telecamera, numero che gira e scene.

local CameraConfig = require("../src/ReplicatedStorage/Shared/CameraConfig")
local CameraMotion = require("../src/ReplicatedStorage/Shared/CameraMotion")
local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local LuckMotion = require("../src/ReplicatedStorage/Shared/LuckMotion")
local LuckSceneConfig = require("../src/ReplicatedStorage/Shared/LuckSceneConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")

local FRAME_SECONDS = 1 / 60

local events = table.clone(LuckConfig.EVENTS)
table.insert(events, LuckConfig.WORLD_END)
for _, event in LuckConfig.OWN_EVENTS do
	table.insert(events, event)
end

-- Una corsa con soli cambi automatici, arrivata all'ultima marcia: è il caso con meno tempo.
local function createRun(car)
	local run = RaceMath.newRun(car, { rarity = 5, hasStarted = true, isBurned = false })
	local elapsed = 0
	while RaceMath.canShift(run) do
		elapsed += FRAME_SECONDS
		RaceMath.advance(run, elapsed)
	end
	return run, elapsed
end

local function forEachScene(check)
	for _, car in { CarConfig.CAR_LIST[1], CarConfig.CAR_LIST[#CarConfig.CAR_LIST] } do
		for _, event in events do
			local run, elapsed = createRun(car)
			local rarity = math.max(event.minRarity, 40)
			local normal = RaceMath.getRarityDistance(car, run.rarity)
			local result = {
				eventId = event.id,
				rarity = rarity,
				distance = if event.id == "NoEvent"
					then normal
					else RaceMath.getEventDistance(event, car, rarity, normal, 0.5),
			}
			check(run, result, elapsed, event)
		end
	end
end

return {
	["l'auto non torna mai indietro e dopo il rallentatore è nella posizione ufficiale"] = function()
		forEachScene(function(run, result, startSeconds, event)
			RaceMath.applyLuck(run, result)
			local timeline = LuckMotion.getTimeline(run, result)
			local finishSeconds = RaceMath.getFinishSeconds(run)
			assert(timeline.normalSeconds <= finishSeconds, `{event.id}: finisce troppo tardi`)
			assert(timeline.sceneEndSeconds <= finishSeconds + 0.001, event.id)
			local slowMotion = { anchor = nil, lag = 0 }
			local elapsed, last, largestLag = startSeconds, 0, 0
			while elapsed < finishSeconds + 1 do
				RaceMath.advance(run, elapsed)
				local distance = RaceMath.getVisualDistance(run, elapsed)
				local hold = LuckMotion.getHold(timeline, elapsed)
				local shown, missing = LuckMotion.slowDown(slowMotion, distance, hold)
				assert(shown >= last - 0.001, `{event.id}: torna indietro a {elapsed}`)
				assert(shown <= distance + 0.001)
				if elapsed >= timeline.normalSeconds then
					assert(math.abs(shown + missing - distance) < 0.05 * math.max(distance, 1))
					assert(hold == 0)
				end
				if elapsed >= timeline.normalSeconds + 2 * FRAME_SECONDS then
					assert(shown == distance and missing == 0, event.id)
				end
				largestLag = math.max(largestLag, slowMotion.lag)
				last = shown
				elapsed += FRAME_SECONDS
			end
			assert(largestLag > 0, "il rallentatore non si vede")
		end)
	end,

	["se il server rifiuta l'ultimo click non c'è uno scatto"] = function()
		local slowMotion = { anchor = nil, lag = 0 }
		LuckMotion.slowDown(slowMotion, 100, 0.65)
		local before = LuckMotion.slowDown(slowMotion, 150, 0.65)
		local after, missing = LuckMotion.slowDown(slowMotion, 150, 0)
		assert(math.abs(before - after) < 0.001 and math.abs(150 + missing - after) < 0.001)
		local settled, none = LuckMotion.slowDown(slowMotion, 151, 0)
		assert(settled == 151 and none == 0)
	end,

	["finché si può cambiare marcia non c'è né rallentatore né primo piano"] = function()
		local car = CarConfig.CAR_LIST[1]
		local run = RaceMath.newRun(car, { rarity = 5, hasStarted = true, isBurned = false })
		assert(LuckMotion.getTimeline(run, nil) == nil)
		assert(LuckMotion.getHold(nil, 3) == 0)
		local closeShare, hoodShare = LuckMotion.getCameraShares(nil, 3)
		assert(closeShare == 0 and hoodShare == 0)
	end,

	["senza risposta del server il numero gira e allo scadere tutto è normale"] = function()
		local run, elapsed = createRun(CarConfig.CAR_LIST[1])
		local timeline = LuckMotion.getTimeline(run, nil)
		assert(LuckMotion.getHold(timeline, elapsed) > 0)
		assert(LuckMotion.getSpinProgress(timeline, 14) == 0)
		assert(LuckMotion.getHold(timeline, RaceConfig.DURATION_SECONDS) == 0)
		assert(LuckMotion.getCameraShares(timeline, RaceConfig.DURATION_SECONDS) == 0)
	end,

	["il numero si allunga, non supera mai quello vero e si ferma lì"] = function()
		for _, rarity in { 2, 7, 45, 340.6, 9999999, 10000000, 123456789, 2000000000, 1e12 } do
			for _, randomValue in { 0, 0.37, 0.999999 } do
				local lastCount = 0
				for step = 0, 200 do
					local shown = LuckMotion.getSpinRarity(rarity, step / 200, randomValue)
					local count = LuckMotion.getDigitCount(shown)
					assert(shown <= rarity and shown >= RaceConfig.MIN_RARITY, `{rarity}: {shown}`)
					assert(count >= lastCount, `{rarity}: perde una cifra`)
					lastCount = count
				end
				assert(LuckMotion.getSpinRarity(rarity, 1, randomValue) == math.floor(rarity))
			end
		end
	end,

	["il livello 0 dura meno degli eventi e non ha né scena né colpo"] = function()
		local none = LuckMotion.getScene("NoEvent")
		assert(none.look == nil and none.kick == nil)
		for _, event in events do
			if event.id ~= "NoEvent" then
				assert(none.landSeconds < event.suspenseSeconds, event.id)
			end
		end
	end,

	["le tre scene sono diverse e si vedono"] = function()
		local looks = {}
		for _, eventId in { "Tailwind", "SuperTurbo", "MegaNitro" } do
			local look = LuckMotion.getScene(eventId).look
			assert(look and not looks[look], eventId)
			looks[look] = true
		end
		for eventId in LuckSceneConfig.SCENES do
			assert(LuckConfig.getEvent(eventId), `{eventId} non esiste`)
		end
	end,

	["la raffica gira attorno all'auto, nella sua corsia, e finisce con la scena"] = function()
		local sceneSeconds = LuckConfig.getEvent("Tailwind").sceneSeconds
		local count = LuckSceneConfig.GUST_ARM_COUNT * LuckSceneConfig.GUST_ARM_PIECES
		for step = 1, 99 do
			local left, right, above = 0, 0, 0
			for index = 1, count do
				local x, y, _, _, opacity =
					LuckMotion.getGust(index, sceneSeconds * step / 100, sceneSeconds)
				if x then
					assert(math.abs(x) < RaceConfig.LANE_WIDTH_STUDS / 2 and y > 0)
					assert(opacity >= 0 and opacity <= 1)
					left += if x < -3 then 1 else 0
					right += if x > 3 then 1 else 0
					above += if y > 7 then 1 else 0
				end
			end
			assert(left > 2 and right > 2 and above > 2, "il vortice ha dei buchi")
		end
		assert(LuckMotion.getGust(1, sceneSeconds + 0.01, sceneSeconds) == nil)
	end,

	["le bombole escono e rientrano senza sparire di colpo"] = function()
		assert(LuckMotion.getBottlePose(0, 4) == 0 and LuckMotion.getBottlePose(4, 4) == 0)
		assert(math.abs(LuckMotion.getBottlePose(2, 4) - 1) < 0.001)
		local last = 0
		for step = 1, 240 do
			local scale = LuckMotion.getBottlePose(step / 60, 4)
			assert(scale >= 0 and scale < 1.3 and math.abs(scale - last) < 0.25)
			last = scale
		end
	end,

	["la telecamera entra e torna senza scatti, prima della fine"] = function()
		forEachScene(function(run, result, startSeconds, event)
			RaceMath.applyLuck(run, result)
			local timeline = LuckMotion.getTimeline(run, result)
			local finishSeconds = RaceMath.getFinishSeconds(run)
			local last = CameraConfig.CHASE
			local closest = 0
			local elapsed = startSeconds
			while elapsed <= finishSeconds do
				local closeShare, hoodShare = LuckMotion.getCameraShares(timeline, elapsed)
				local shot =
					CameraMotion.addLuckShot(CameraConfig.CHASE, closeShare, hoodShare, 1, 0)
				for key, value in shot do
					assert(math.abs(value - last[key]) < 2.5, `{event.id}: {key} a {elapsed}`)
				end
				-- Mai dentro l'auto.
				assert(math.max(math.abs(shot.x) - 4, math.abs(shot.z) - 8, shot.y - 6) > 0)
				closest = math.max(closest, closeShare)
				last = shot
				elapsed += FRAME_SECONDS
			end
			assert(closest > 0.95, `{event.id}: il primo piano non arriva`)
			assert(LuckMotion.getCameraShares(timeline, finishSeconds) == 0)
		end)
	end,
}

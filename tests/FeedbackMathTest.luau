-- Controlla numero che conta, rimbalzo, tono dei click e del motore.

local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local FeedbackMath = require("../src/ReplicatedStorage/Shared/FeedbackMath")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local SoundConfig = require("../src/ReplicatedStorage/Shared/SoundConfig")

local HIGHEST_RARITY = LuckConfig.WORLD_END.minRarity

local function assertCounts(fromRarity: number, toRarity: number)
	local previous = fromRarity
	for step = 0, 20 do
		local seconds = FeedbackConfig.COUNT_SECONDS * step / 20
		local shown = FeedbackMath.getCountedRarity(fromRarity, toRarity, seconds)
		if toRarity > fromRarity then
			assert(shown >= previous and shown <= toRarity, "il numero torna indietro")
		else
			assert(shown <= previous and shown >= toRarity, "il numero torna indietro")
		end
		previous = shown
	end
	assert(previous == toRarity, "il numero non arriva al valore esatto")
end

return {
	["le monete contano dal vecchio al nuovo totale, sempre intere"] = function()
		local previous = 552
		for step = 0, 20 do
			local countSeconds = FeedbackConfig.COINS_COUNT_SECONDS * step / 20
			local coins = FeedbackMath.getCountedCoins(552, 1560, countSeconds)
			assert(coins >= previous and coins % 1 == 0)
			previous = coins
		end
		assert(FeedbackMath.getCountedCoins(552, 1560, 0) == 552)
		assert(previous == 1560)
	end,

	["un motore che tossisce scende di tono e torna, gli altri no"] = function()
		local lowest = 1
		for step = 0, 1000 do
			assert(FeedbackMath.getSputter(0, step / 100) == 1)
			local pitch = FeedbackMath.getSputter(0.2, step / 100)
			assert(pitch >= 0.8 and pitch <= 1)
			lowest = math.min(lowest, pitch)
		end
		assert(lowest < 0.9)
	end,

	["il numero conta dal vecchio al nuovo valore senza tornare indietro"] = function()
		assertCounts(200, 12093)
		assertCounts(12093, 200)
		assertCounts(RaceConfig.MIN_RARITY, HIGHEST_RARITY)
		assertCounts(500, 500)
	end,

	["il numero finisce di contare prima di sparire e la scritta torna normale"] = function()
		assert(FeedbackConfig.COUNT_SECONDS < 1 and FeedbackConfig.BOUNCE_SECONDS < 1)
		for _, isDrop in { true, false } do
			assert(FeedbackMath.getBounceScale(FeedbackConfig.BOUNCE_SECONDS, isDrop) == 1)
			assert(FeedbackMath.getBounceScale(100, isDrop) == 1)
		end
		assert(FeedbackMath.getBounceScale(0, false) > 1, "se sale la scritta cresce")
		assert(FeedbackMath.getBounceScale(0, true) < 1, "se scende si restringe")
	end,

	["il click sale di poco con la rarità, senza diventare acuto"] = function()
		local previous = 0
		local rarity = RaceConfig.MIN_RARITY
		while rarity <= HIGHEST_RARITY do
			local pitch = FeedbackMath.getClickPitch(rarity)
			assert(pitch > previous, `il tono non sale a {rarity}`)
			previous = pitch
			rarity *= 3
		end
		assert(previous <= FeedbackConfig.MAX_CLICK_PITCH and previous < 1.5)
	end,

	["il motore sale mentre si carica e in corsa resta più basso"] = function()
		local idleVolume, idlePitch = FeedbackMath.getChargeEngine(0)
		local halfVolume, halfPitch = FeedbackMath.getChargeEngine(0.5)
		local fullVolume, fullPitch = FeedbackMath.getChargeEngine(1)
		assert(idleVolume < halfVolume and halfVolume < fullVolume)
		assert(idlePitch < halfPitch and halfPitch < fullPitch)
		assert(FeedbackConfig.CRUISE_ENGINE_VOLUME < halfVolume)
	end,

	["in ogni marcia il motore risale, senza superare il tono della partenza"] = function()
		assert(FeedbackMath.getGearPitch(0) < FeedbackMath.getGearPitch(0.5))
		assert(FeedbackMath.getGearPitch(0.5) < FeedbackMath.getGearPitch(1))
		assert(FeedbackMath.getGearPitch(1) < FeedbackConfig.CHARGED_ENGINE_PITCH)
	end,

	["dopo l'ultimo cambio il tono riparte da dov'era e sale, meno che alla partenza"] = function()
		for _, startRevs in { 0.1, 0.9 } do
			local previous = FeedbackMath.getGearPitch(startRevs)
			assert(FeedbackMath.getFinalPitch(startRevs, 0) == previous)
			for step = 1, 10 do
				local pitch = FeedbackMath.getFinalPitch(startRevs, step / 10)
				assert(pitch > previous)
				previous = pitch
			end
			assert(previous < FeedbackConfig.CHARGED_ENGINE_PITCH)
		end
	end,

	["l'accelerazione sfuma prima che l'audio finisca"] = function()
		assert(FeedbackMath.getGearVolume(2) == SoundConfig.EFFECTS.Gear.volume)
		assert(FeedbackMath.getGearVolume(0.1) < SoundConfig.EFFECTS.Gear.volume)
		assert(FeedbackMath.getGearVolume(0) == 0)
	end,

	["la fiammata cresce con la precisione e un cambio sbagliato non ce l'ha"] = function()
		assert(FeedbackMath.getFlameScale("Miss", 0) == 0)
		local edge = FeedbackMath.getFlameScale("Good", 0)
		local near = FeedbackMath.getFlameScale("Good", 1 - RaceConfig.PERFECT_ZONE_SHARE)
		assert(edge > 0 and near > edge)
		assert(FeedbackMath.getFlameScale("Perfect", 1) > near)
	end,

	["la scia ha un gradino per ogni soglia e cresce sempre"] = function()
		local stages = FeedbackConfig.TRAIL_STAGES
		assert(stages[1].minRarity == RaceConfig.MIN_RARITY)
		for index, stage in stages do
			assert(FeedbackMath.getTrailStage(stage.minRarity) == index)
			local previous = stages[index - 1]
			if previous then
				assert(FeedbackMath.getTrailStage(stage.minRarity - 1) == index - 1)
				assert(
					stage.widthStuds > previous.widthStuds and stage.maxStuds > previous.maxStuds
				)
			end
		end
		assert(FeedbackMath.getTrailStage(HIGHEST_RARITY) == #stages)
	end,

	["la rarità arriva da sotto se sale, da sopra se scende, e si ferma al suo posto"] = function()
		assert(FeedbackMath.getRarityLift(200, 5000, 0) > 0)
		assert(FeedbackMath.getRarityLift(5000, 200, 0) < 0)
		assert(FeedbackMath.getRarityLift(500, 500, 0) == 0)
		assert(FeedbackMath.getRarityLift(200, 5000, FeedbackConfig.COUNT_SECONDS) == 0)
	end,

	["l'effetto della velocità cresce per tutte le auto e poi si ferma"] = function()
		assert(FeedbackMath.getRush(0) == 0 and FeedbackMath.getWheelBlur(0) == 0)
		assert(FeedbackMath.getRush(FeedbackConfig.RUSH_MIN_SPEED) == 0)
		local previous = 0
		for _, speed in { 40, 80, 200, 400 } do
			local rush = FeedbackMath.getRush(speed)
			assert(rush > previous and rush < 1)
			previous = rush
		end
		assert(FeedbackMath.getRush(5000) == 1 and FeedbackMath.getWheelBlur(5000) == 1)
	end,

	["la scia si allunga con la velocità a ogni gradino"] = function()
		for index in FeedbackConfig.TRAIL_STAGES do
			local slow = FeedbackMath.getTrailStuds(index, 0)
			local fast = FeedbackMath.getTrailStuds(index, 100)
			assert(slow > 0 and fast > slow)
			assert(FeedbackMath.getTrailStuds(index, 5000) > fast)
		end
	end,

	["un sorpasso conta una volta sola, anche tra auto appaiate"] = function()
		local margin = FeedbackConfig.OVERTAKE_MARGIN_METERS
		local isAhead, overtakes = false, 0
		-- Al via sono pari, poi l'avversario va avanti, si resta appaiati e lo si supera.
		for _, lead in { 0, 1, margin + 1, 1, -1, 1, -1, -margin - 1, -1, 1, -margin * 5 } do
			local isStillAhead = FeedbackMath.isOpponentAhead(isAhead, lead)
			if isAhead and not isStillAhead then
				overtakes += 1
			end
			isAhead = isStillAhead
		end
		assert(overtakes == 1)
	end,

	["il nome di chi si supera scivola indietro e svanisce"] = function()
		local seconds = FeedbackConfig.OVERTAKE_NAME_SECONDS
		local startX, startY, _, startOpacity = FeedbackMath.getOvertakePose(0)
		local endX, endY, _, endOpacity = FeedbackMath.getOvertakePose(seconds)
		assert(endX > startX and endY > startY and endX < 0.4 and endY < 0.8)
		assert(startOpacity == 1 and endOpacity == 0)
		local _, _, _, lateOpacity = FeedbackMath.getOvertakePose(math.huge)
		assert(lateOpacity == 0)
	end,

	["lo scossone si spegne"] = function()
		assert(FeedbackMath.getShakeStrength(0) == 1)
		assert(FeedbackMath.getShakeStrength(FeedbackConfig.SHAKE_SECONDS) == 0)
		assert(FeedbackMath.getShakeStrength(math.huge) == 0)
	end,
}

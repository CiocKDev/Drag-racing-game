-- Controlla che la zona da cliccare stia al centro delle barre e che il disegno non cambi i tempi.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local GaugeMotion = require("../src/ReplicatedStorage/Shared/GaugeMotion")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")

local START = { hasStarted = true, isBurned = false, rarity = 50 }

return {
	["il momento esatto sta al centro, a ogni marcia di ogni auto"] = function()
		for _, car in CarConfig.CAR_LIST do
			local run = RaceMath.newRun(car, START)
			while RaceMath.canShift(run) do
				local zoneStart, zoneEnd = RaceMath.getGreenZone(run)
				assert(zoneStart and zoneEnd)
				local ideal = (zoneStart + zoneEnd) / 2
				local left = GaugeMotion.getPosition(zoneStart, ideal)
				local right = GaugeMotion.getPosition(zoneEnd, ideal)
				assert(math.abs(GaugeMotion.getPosition(ideal, ideal) - 0.5) < 1e-9)
				assert(left > 0.2 and left < 0.5 and right > 0.5 and right < 0.85, car.id)
				-- La zona verde si legge meglio di prima, quando la barra era proporzionale al tempo.
				assert(right - left > zoneEnd - zoneStart, car.id)
				-- Cliccando nel momento esatto si resta in gara e si passa alla marcia dopo.
				local seconds = run.gearStartSeconds + ideal * RaceMath.getGearSeconds(run)
				RaceMath.advance(run, seconds)
				assert(RaceMath.shift(run, seconds, 0.5))
				assert(run.lastShiftQuality == "Perfect", car.id)
			end
		end
	end,

	["anche la carica ideale della partenza sta al centro"] = function()
		local ideal = RaceConfig.IDEAL_HOLD_SECONDS / RaceConfig.BURN_HOLD_SECONDS
		assert(math.abs(GaugeMotion.getPosition(ideal, ideal) - 0.5) < 1e-9)
	end,

	["la lancetta va sempre avanti, dal bordo sinistro al destro"] = function()
		for _, ideal in { 0.55, 0.75, 0.87 } do
			local previous = -1
			for step = 0, 100 do
				local position = GaugeMotion.getPosition(step / 100, ideal)
				assert(position > previous)
				previous = position
			end
			assert(
				GaugeMotion.getPosition(-1, ideal) == 0 and GaugeMotion.getPosition(2, ideal) == 1
			)
		end
	end,

	["i colori vanno da 0 a 1, sempre in ordine, anche con zone strettissime o larghissime"] = function()
		for _, zone in { { 0.8, 0.86 }, { 0.8299, 0.8301 }, { 0.02, 0.98 }, {} } do
			local stops = GaugeMotion.getGearStops(zone[1], zone[2])
			assert(stops[1].position == 0 and stops[#stops].position == 1)
			-- Roblox accetta al massimo 20 colori in una sfumatura.
			assert(#stops <= 20)
			for index = 2, #stops do
				assert(stops[index].position > stops[index - 1].position)
			end
		end
	end,

	["dove la barra è verde o gialla il click è azzeccato"] = function()
		local stops = GaugeMotion.getGearStops(0.8, 0.9)
		local left = GaugeMotion.getPosition(0.8, 0.85)
		local right = GaugeMotion.getPosition(0.9, 0.85)
		for _, stop in stops do
			if stop.tone == "Good" or stop.tone == "Perfect" then
				assert(stop.position >= left - 1e-9 and stop.position <= right + 1e-9)
			end
		end
	end,

	["le animazioni finiscono e da spente non danno numeri impossibili"] = function()
		for _, seconds in { 5, math.huge } do
			assert(GaugeMotion.getFlashOpacity(seconds) == 0)
			assert(GaugeMotion.getEntrance(seconds) == 1)
			local _, ringOpacity = GaugeMotion.getRing(seconds)
			local _, gearOpacity = GaugeMotion.getOldGear(seconds)
			assert(ringOpacity == 0 and gearOpacity == 0)
			for index = 1, FeedbackConfig.GAUGE_SPARK_COUNT do
				local x, y, size =
					GaugeMotion.getSpark(index, FeedbackConfig.GAUGE_SPARK_COUNT, seconds)
				assert(x == x and y == y and size == 0)
			end
		end
		assert(math.abs(GaugeMotion.getEntrance(0)) < 1e-9)
		assert(GaugeMotion.getFlashOpacity(0) == FeedbackConfig.GAUGE_FLASH_OPACITY)
	end,
}

-- Controlla il passaggio tra le zone: quando si annuncia, sfumatura, lampo e nome.

local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")
local ZoneTransition = require("../src/ReplicatedStorage/Shared/ZoneTransition")

local BORDER = ZoneConfig.getZoneStart(2)

return {
	["ogni portale si annuncia una volta, proprio al confine"] = function()
		local state = ZoneTransition.new(0)
		local entered = 0
		for distance = 0, ZoneConfig.ROAD_LENGTH - 1, 10 do
			if ZoneTransition.advance(state, distance) == "Enter" then
				entered += 1
				assert(ZoneConfig.getZoneStart(entered + 1) == distance)
			end
		end
		assert(entered == #ZoneConfig.ZONES - 1)
	end,

	["una correzione del server sul confine non ripete l'annuncio"] = function()
		local state = ZoneTransition.new(BORDER - 10)
		assert(ZoneTransition.advance(state, BORDER + 1) == "Enter")
		assert(ZoneTransition.advance(state, BORDER - 1) == "Change")
		assert(ZoneTransition.advance(state, BORDER + 2) == "Change")
		assert(ZoneTransition.advance(state, BORDER + 3) == "None")
	end,

	["tornando al via la zona si ripristina e i portali si annunciano di nuovo"] = function()
		local state = ZoneTransition.new(0)
		-- Un evento raro salta molte zone in un fotogramma: un solo annuncio, per l'ultima.
		assert(ZoneTransition.advance(state, 30000) == "Enter")
		assert(ZoneTransition.advance(state, 0) == "Reset" and state.zoneIndex == 1)
		assert(ZoneTransition.advance(state, BORDER) == "Enter")
	end,

	["la luce sfuma da 0 a 1 senza tornare indietro"] = function()
		assert(ZoneTransition.getBlend(0) == 0)
		assert(ZoneTransition.getBlend(FeedbackConfig.ZONE_BLEND_SECONDS) == 1)
		assert(ZoneTransition.getBlend(math.huge) == 1)
		local previous = 0
		for step = 1, 20 do
			local blend = ZoneTransition.getBlend(FeedbackConfig.ZONE_BLEND_SECONDS * step / 20)
			assert(blend > previous)
			previous = blend
		end
	end,

	["nome e lampo spariscono e il nome non esce mai dal suo spazio"] = function()
		assert(ZoneTransition.getFlashOpacity(0) == FeedbackConfig.ZONE_FLASH_OPACITY)
		assert(ZoneTransition.getFlashOpacity(math.huge) == 0)
		assert(FeedbackConfig.ZONE_FLASH_SECONDS < FeedbackConfig.ZONE_FLASH_GAP_SECONDS)
		for step = 0, 50 do
			local scale = ZoneTransition.getNamePose(FeedbackConfig.ZONE_NAME_SECONDS * step / 50)
			assert(scale > 0 and scale <= 1)
		end
		local _, opacity = ZoneTransition.getNamePose(FeedbackConfig.ZONE_NAME_SECONDS / 2)
		assert(opacity == 1)
		_, opacity = ZoneTransition.getNamePose(math.huge)
		assert(opacity == 0)
	end,
}

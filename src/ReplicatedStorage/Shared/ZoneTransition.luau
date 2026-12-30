--!strict
-- Il passaggio da una zona all'altra: quando si attraversa un portale, quanto è sfumata la luce e come
-- compaiono lampo e nome. Modulo puro.

local FeedbackConfig = require("./FeedbackConfig")
local ZoneConfig = require("./ZoneConfig")

-- Tornare indietro di più vuol dire una nuova corsa o la lobby; di meno è una correzione del server.
local RESET_METERS = 100

-- Enter: attraversato un portale. Change: tornati di poco indietro oltre il portale, o di nuovo avanti.
-- Reset: saltati indietro, per esempio al via.
export type Step = "None" | "Enter" | "Change" | "Reset"

export type State = {
	distance: number,
	zoneIndex: number,
	-- La zona più lontana di questa corsa: ogni portale si annuncia una volta sola.
	furthestZoneIndex: number,
}

local ZoneTransition = {}

function ZoneTransition.new(distance: number): State
	local zoneIndex = ZoneConfig.getZoneIndexAt(distance)
	return { distance = distance, zoneIndex = zoneIndex, furthestZoneIndex = zoneIndex }
end

function ZoneTransition.advance(state: State, distance: number): Step
	local previousDistance = state.distance
	local previousZoneIndex = state.zoneIndex
	state.distance = distance
	state.zoneIndex = ZoneConfig.getZoneIndexAt(distance)
	if distance < previousDistance - RESET_METERS then
		state.furthestZoneIndex = state.zoneIndex
		return "Reset"
	end
	if state.zoneIndex > state.furthestZoneIndex then
		state.furthestZoneIndex = state.zoneIndex
		return "Enter"
	end
	return if state.zoneIndex ~= previousZoneIndex then "Change" else "None"
end

-- Quanto la luce è già quella della nuova zona, da 0 a 1.
function ZoneTransition.getBlend(seconds: number): number
	local progress = math.clamp(seconds / FeedbackConfig.ZONE_BLEND_SECONDS, 0, 1)
	return progress ^ 2 * (3 - 2 * progress)
end

-- Quanto il lampo copre lo schermo, da 0 a 1: subito al massimo, poi sfuma.
function ZoneTransition.getFlashOpacity(seconds: number): number
	local progress = math.clamp(seconds / FeedbackConfig.ZONE_FLASH_SECONDS, 0, 1)
	return FeedbackConfig.ZONE_FLASH_OPACITY * (1 - progress) ^ 2
end

-- Grandezza e opacità del nome della zona. Non supera mai 1: non esce dal suo spazio e non copre rarità
-- e contagiri.
function ZoneTransition.getNamePose(seconds: number): (number, number)
	local progress = math.clamp(seconds / FeedbackConfig.ZONE_NAME_SECONDS, 0, 1)
	local grow = math.clamp(progress / 0.12, 0, 1)
	local fade = math.clamp((progress - 0.7) / 0.3, 0, 1)
	return 0.4 + 0.6 * (1 - (1 - grow) ^ 3), 1 - fade
end

return ZoneTransition

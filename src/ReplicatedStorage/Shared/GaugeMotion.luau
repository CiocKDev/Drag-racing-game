--!strict
-- Contagiri e barra della carica: dove sta la lancetta e come si animano a ogni cambio e alla partenza.
-- Modulo puro: cambia solo il disegno, mai i tempi entro cui si deve cliccare.

local FeedbackConfig = require("./FeedbackConfig")
local RaceConfig = require("./RaceConfig")

-- Base: niente da fare. Good e Perfect: la zona verde e il suo centro. Limit: troppo tardi.
export type Tone = "Base" | "Good" | "Perfect" | "Limit"
export type Stop = { position: number, tone: Tone }

-- Quanto è sfumato il bordo della zona verde, in parti di barra.
local EDGE_BLUR = 0.03
local MIN_STOP_GAP = 0.002

local GaugeMotion = {}

local function getProgress(seconds: number, duration: number): number
	return math.clamp(seconds / duration, 0, 1)
end

-- Dove disegnare un valore da 0 a 1, perché ideal stia al centro della barra. Gli estremi restano fermi e
-- la lancetta accelera in modo continuo, senza scatti.
function GaugeMotion.getPosition(value: number, ideal: number): number
	return math.clamp(value, 0, 1) ^ (math.log(0.5) / math.log(ideal))
end

-- I colori del contagiri, dal bordo sinistro al destro, sfumati tra l'uno e l'altro. Dopo l'ultimo cambio la
-- zona verde non c'è.
function GaugeMotion.getGearStops(zoneStart: number?, zoneEnd: number?): { Stop }
	local stops: { Stop } = { { position = 0, tone = "Base" } }
	local function add(position: number, tone: Tone)
		-- Due colori nello stesso punto non sono ammessi in una sfumatura.
		if position > stops[#stops].position + MIN_STOP_GAP and position < 1 - MIN_STOP_GAP then
			table.insert(stops, { position = position, tone = tone })
		end
	end
	if zoneStart and zoneEnd then
		local ideal = (zoneStart + zoneEnd) / 2
		local perfectHalf = (zoneEnd - zoneStart) / 2 * RaceConfig.PERFECT_ZONE_SHARE
		local left = GaugeMotion.getPosition(zoneStart, ideal)
		local right = GaugeMotion.getPosition(zoneEnd, ideal)
		local perfectLeft = GaugeMotion.getPosition(ideal - perfectHalf, ideal)
		local perfectRight = GaugeMotion.getPosition(ideal + perfectHalf, ideal)
		add(left - EDGE_BLUR, "Base")
		add(left, "Good")
		add((left + perfectLeft) / 2, "Good")
		add(perfectLeft, "Perfect")
		add(perfectRight, "Perfect")
		add((right + perfectRight) / 2, "Good")
		add(right, "Good")
		add(right + EDGE_BLUR, "Base")
		table.insert(stops, { position = 1, tone = "Limit" :: Tone })
	else
		table.insert(stops, { position = 1, tone = "Base" :: Tone })
	end
	return stops
end

-- Il lampo sulla barra, da 0 a 1: subito al massimo, poi sfuma.
function GaugeMotion.getFlashOpacity(seconds: number): number
	return FeedbackConfig.GAUGE_FLASH_OPACITY
		* (1 - getProgress(seconds, FeedbackConfig.GAUGE_FLASH_SECONDS)) ^ 2
end

-- L'anello che si allarga dalla barra: quanto è uscito, in altezze della barra, e quanto si vede.
function GaugeMotion.getRing(seconds: number): (number, number)
	local progress = getProgress(seconds, FeedbackConfig.GAUGE_RING_SECONDS)
	return FeedbackConfig.GAUGE_RING_SPREAD * (1 - (1 - progress) ^ 2), 1 - progress
end

-- Una scintilla che salta dalla lancetta: spostamento in altezze della barra, verso destra e verso il
-- basso, e grandezza da 0 a 1.
function GaugeMotion.getSpark(
	index: number,
	count: number,
	seconds: number
): (number, number, number)
	local progress = getProgress(seconds, FeedbackConfig.GAUGE_SPARK_SECONDS)
	-- A ventaglio verso l'alto, una lunga e una corta.
	local angle = math.rad(-165 + 150 * (index - 1) / math.max(count - 1, 1))
	local reach = if index % 2 == 0 then 2.6 else 1.8
	return math.cos(angle) * reach * progress,
		math.sin(angle) * reach * progress + 1.6 * progress ^ 2,
		1 - progress
end

-- L'ingresso del contagiri alla partenza, da 0 (nascosto) a 1 (al suo posto): lo supera un po' e torna.
function GaugeMotion.getEntrance(seconds: number): number
	local rest = getProgress(seconds, FeedbackConfig.GAUGE_ENTRANCE_SECONDS) - 1
	return 1 + 2.7 * rest ^ 3 + 1.7 * rest ^ 2
end

-- Il numero della marcia appena lasciata: quanto è salito, da 0 a 1, e quanto si vede ancora.
function GaugeMotion.getOldGear(seconds: number): (number, number)
	local progress = getProgress(seconds, FeedbackConfig.GAUGE_OLD_GEAR_SECONDS)
	return 1 - (1 - progress) ^ 2, 1 - progress
end

return GaugeMotion

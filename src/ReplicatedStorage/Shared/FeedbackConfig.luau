--!strict
-- Numeri e suoni di ciò che risponde a un click: rarità che rimbalza, scossone, click e motore.
-- Non cambiano il risultato della corsa.

local Types = require("./Types")

-- Colpo di telecamera a ogni cambio: scossone e quanto si allarga la visuale, in gradi.
local SHIFT_KICKS: { [Types.ClickQuality]: Types.ShiftKick } = {
	Miss = { shakeDegrees = 0.3, zoomDegrees = 1.5 }, -- provvisorio
	Good = { shakeDegrees = 0.7, zoomDegrees = 5 }, -- provvisorio
	Perfect = { shakeDegrees = 1.1, zoomDegrees = 9 }, -- provvisorio
}

-- La scia cresce con la rarità.
local TRAIL_STAGES: { Types.TrailStage } = {
	{ minRarity = 2, look = "Line", widthStuds = 0.5, maxStuds = 110 }, -- provvisorio
	{ minRarity = 100, look = "Double", widthStuds = 0.65, maxStuds = 150 }, -- provvisorio
	{ minRarity = 10000, look = "Flame", widthStuds = 0.9, maxStuds = 190 }, -- provvisorio
	{ minRarity = 1000000, look = "Rainbow", widthStuds = 1.2, maxStuds = 240 }, -- provvisorio
}

-- Fuochi d'artificio della vittoria: quando scoppiano e dove, in studs dall'auto. Sono tutti davanti alla
-- telecamera, che è ferma, e più in alto della strada.
local FIREWORKS: { Types.Firework } = {
	{ seconds = 0, x = -42, y = 34 }, -- provvisorio
	{ seconds = 0.25, x = 46, y = 40 }, -- provvisorio
	{ seconds = 0.7, x = 4, y = 46 }, -- provvisorio
	{ seconds = 1.1, x = -62, y = 42 }, -- provvisorio
	{ seconds = 1.4, x = 60, y = 30 }, -- provvisorio
	{ seconds = 1.9, x = -24, y = 40 }, -- provvisorio
	{ seconds = 2.2, x = 28, y = 34 }, -- provvisorio
	{ seconds = 2.8, x = -52, y = 30 }, -- provvisorio
	{ seconds = 3, x = 52, y = 44 }, -- provvisorio
	{ seconds = 3.5, x = 0, y = 38 }, -- provvisorio
}

local FeedbackConfig = {
	FIREWORKS = FIREWORKS,
	FIREWORK_SPARKS = 70, -- provvisorio
	-- Da questa velocità, in metri al secondo, compaiono linee di velocità e vento; a quella piena sono al
	-- massimo.
	RUSH_MIN_SPEED = 25, -- provvisorio
	RUSH_FULL_SPEED = 500, -- provvisorio
	-- Lo stesso per le ruote sfocate, che si vedono molto prima.
	WHEEL_BLUR_MIN_SPEED = 12, -- provvisorio
	WHEEL_BLUR_FULL_SPEED = 45, -- provvisorio
	-- La lunghezza massima della scia, rispetto a quella del suo gradino, da piano ad alta velocità.
	SLOW_TRAIL_SHARE = 0.6, -- provvisorio
	FAST_TRAIL_SHARE = 2, -- provvisorio

	-- Sorpasso. Metri di distacco che servono perché conti: due auto appaiate si supererebbero di continuo.
	OVERTAKE_MARGIN_METERS = 3, -- provvisorio
	OVERTAKE_NAME_SECONDS = 1.2, -- provvisorio
	OVERTAKE_FLASH_SECONDS = 0.4, -- provvisorio
	OVERTAKE_KICK = { shakeDegrees = 0.2, zoomDegrees = 4 } :: Types.ShiftKick, -- provvisorio
	TRAIL_STAGES = TRAIL_STAGES,
	-- Grandezza della fiammata agli scarichi: un cambio buono va dalla più piccola alla media, secondo
	-- quanto è vicino al centro della zona verde.
	SMALL_FLAME_SCALE = 0.5, -- provvisorio
	MEDIUM_FLAME_SCALE = 1, -- provvisorio
	PERFECT_FLAME_SCALE = 1.6, -- provvisorio
	-- La nuova rarità arriva da sotto se sale e da sopra se scende, da questa parte di schermo.
	RARITY_LIFT = 0.045, -- provvisorio
	SHIFT_KICKS = SHIFT_KICKS,
	-- In quanto tempo il numero conta dalla vecchia alla nuova rarità.
	COUNT_SECONDS = 0.35, -- provvisorio
	-- In quanto tempo salgono le monete a fine corsa.
	COINS_COUNT_SECONDS = 1.2, -- provvisorio
	-- Rimbalzo della scritta: di quanto si ingrandisce, per quanto dura, quante volte oscilla.
	BOUNCE_SCALE = 0.45, -- provvisorio
	BOUNCE_SECONDS = 0.6, -- provvisorio
	BOUNCE_SWINGS = 2.5, -- provvisorio
	-- Se la rarità scende la scritta si restringe, meno di quanto cresce quando sale.
	DROP_SCALE = -0.25, -- provvisorio

	-- Coriandoli del record superato: quanti per ogni colore e per quanto cadono.
	CONFETTI_PER_COLOR = 25, -- provvisorio
	CONFETTI_SECONDS = 1.8, -- provvisorio

	-- Passaggio di un portale: colpo di telecamera, luce che sfuma nella nuova zona, lampo e nome.
	PORTAL_KICK = { shakeDegrees = 0.5, zoomDegrees = 12 } :: Types.ShiftKick, -- provvisorio
	ZONE_BLEND_SECONDS = 0.5, -- provvisorio
	ZONE_FLASH_SECONDS = 0.45, -- provvisorio
	-- Quanto copre il lampo nel momento più forte, da 0 a 1.
	ZONE_FLASH_OPACITY = 0.55, -- provvisorio
	-- Negli eventi rari si passano molti portali in un attimo: lampi più fitti darebbero fastidio agli occhi.
	ZONE_FLASH_GAP_SECONDS = 1, -- provvisorio
	ZONE_NAME_SECONDS = 1.6, -- provvisorio
	-- Particelle della nuova zona, per ogni colore, sprigionate dal portale.
	PORTAL_MOTES_PER_COLOR = 14, -- provvisorio

	SHAKE_SECONDS = 0.25, -- provvisorio
	-- Campo visivo normale della telecamera, in gradi.
	FIELD_OF_VIEW_DEGREES = 70,

	-- Audio di "Roblox" e "Roblox Resources", liberi in ogni esperienza.
	-- Provvisori: quelli definitivi arrivano con il punto 4.5 della ROADMAP.
	ENGINE_SOUND_ID = "rbxassetid://80317022777602", -- Car-Engine-Loop
	GEAR_SOUND_ID = "rbxassetid://124958986496512", -- Engine-Accelerate
	BURNED_SOUND_ID = "rbxassetid://87646813759701", -- Engine-Stop
	MISS_SOUND_ID = "rbxassetid://17208353912", -- Roblox GUI - Negative: tonfo sordo
	HIT_SOUND_ID = "rbxassetid://16480567946", -- Pinball_Bumper_Weighted_Click_01: colpo caldo
	PERFECT_SOUND_ID = "rbxassetid://16480570385", -- Pinball_Bumper_Low_Bells_05: campana morbida
	RECORD_SOUND_ID = "rbxassetid://12222253", -- victory.wav: fanfara breve

	-- Volume di tutto insieme: è il primo numero da toccare se è troppo forte o troppo piano.
	MASTER_VOLUME = 0.8, -- provvisorio
	-- Attenua le frequenze acute, quelle che stancano. In decibel.
	HIGH_GAIN_DECIBELS = -8, -- provvisorio
	MISS_VOLUME = 0.4, -- provvisorio
	HIT_VOLUME = 0.35, -- provvisorio
	-- La campana si aggiunge al colpo dei click perfetti.
	PERFECT_VOLUME = 0.2, -- provvisorio
	RECORD_VOLUME = 0.35, -- provvisorio
	-- Il click sale di tono con la rarità, di poco: 1 è il suono originale.
	MIN_CLICK_PITCH = 0.9, -- provvisorio
	MAX_CLICK_PITCH = 1.35, -- provvisorio

	-- Motore. Alla partenza è protagonista: più si carica, più sale.
	IDLE_ENGINE_VOLUME = 0.09, -- provvisorio
	IDLE_ENGINE_PITCH = 0.8, -- provvisorio
	CHARGED_ENGINE_VOLUME = 0.3, -- provvisorio
	CHARGED_ENGINE_PITCH = 1.55, -- provvisorio
	-- In corsa il tono scende di colpo a ogni cambio e risale piano: così si sente ogni marcia.
	CRUISE_ENGINE_VOLUME = 0.075, -- provvisorio
	-- Dopo l'ultimo cambio resta solo il motore di fondo: un po' più forte, per coprire l'accelerazione
	-- che sfuma.
	FINAL_ENGINE_VOLUME = 0.105, -- provvisorio
	-- Tono verso cui sale fino alla fine: più alto delle altre marce, più basso della partenza.
	FINAL_ENGINE_PITCH = 1.35, -- provvisorio
	LOW_REVS_PITCH = 0.8, -- provvisorio
	HIGH_REVS_PITCH = 1.15, -- provvisorio
	-- Accelerazione che riparte a ogni marcia, sopra il motore di fondo.
	GEAR_VOLUME = 0.13, -- provvisorio
	-- Più è basso, più l'audio dura: deve coprire anche le marce lunghe.
	GEAR_PITCH = 0.82, -- provvisorio
	-- L'inizio dell'audio è quasi muto: si parte da qui.
	GEAR_SKIP_SECONDS = 0.6,
	-- L'accelerazione sfuma così prima che l'audio finisca, e dopo l'ultimo cambio.
	GEAR_FADE_SECONDS = 0.8, -- provvisorio
	-- La musica della zona sta sotto al motore; al cambio di zona sfuma in questo tempo.
	MUSIC_VOLUME = 0.12, -- provvisorio
	MUSIC_FADE_SECONDS = 1, -- provvisorio
	BURNED_VOLUME = 0.22, -- provvisorio
	-- In quanto tempo il motore passa da un tono e un volume all'altro: niente strappi.
	ENGINE_SMOOTH_SECONDS = 0.12, -- provvisorio
}

return FeedbackConfig

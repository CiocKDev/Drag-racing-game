--!strict
-- Numeri e suoni di ciò che risponde a un click: rarità che rimbalza, scossone, note e motore.
-- Non cambiano il risultato della corsa.

local FeedbackConfig = {
	-- In quanto tempo il numero conta dalla vecchia alla nuova rarità.
	COUNT_SECONDS = 0.35, -- provvisorio
	-- Rimbalzo della scritta: di quanto si ingrandisce, per quanto dura, quante volte oscilla.
	BOUNCE_SCALE = 0.45, -- provvisorio
	BOUNCE_SECONDS = 0.6, -- provvisorio
	BOUNCE_SWINGS = 2.5, -- provvisorio
	-- Se la rarità scende la scritta si restringe, meno di quanto cresce quando sale.
	DROP_SCALE = -0.25, -- provvisorio

	-- Scossone della telecamera, in gradi, dopo un cambio azzeccato e dopo uno sbagliato.
	HIT_SHAKE_DEGREES = 0.9, -- provvisorio
	MISS_SHAKE_DEGREES = 0.35, -- provvisorio
	SHAKE_SECONDS = 0.25, -- provvisorio
	-- Campo visivo della telecamera, in gradi, e quanto si allarga per un attimo a ogni cambio.
	FIELD_OF_VIEW_DEGREES = 70,
	HIT_ZOOM_DEGREES = 7, -- provvisorio
	MISS_ZOOM_DEGREES = 2, -- provvisorio

	-- Audio caricati dall'account ufficiale Roblox, liberi in ogni esperienza.
	-- Provvisori: quelli definitivi arrivano con il punto 4.5 della ROADMAP.
	NOTE_SOUND_ID = "rbxassetid://12221990", -- electronicpingshort.wav
	SHIFT_SOUND_ID = "rbxassetid://12222170", -- switch.wav
	ENGINE_SOUND_ID = "rbxassetid://162670150", -- UFO Idle

	-- Altezza della nota: 1 è il suono originale, 2 un'ottava sopra.
	MIN_NOTE_PITCH = 0.6, -- provvisorio
	MAX_NOTE_PITCH = 3, -- provvisorio
	-- Prima della nota nuova se ne sente una più bassa se la rarità sale, più alta se scende:
	-- così la direzione si riconosce anche quando il numero cambia poco.
	NOTE_LEAD_SEMITONES = 5, -- provvisorio
	NOTE_LEAD_SECONDS = 0.07, -- provvisorio
	NOTE_VOLUME = 0.6, -- provvisorio

	SHIFT_VOLUME = 0.8, -- provvisorio
	HIT_SHIFT_PITCH = 1.2, -- provvisorio
	MISS_SHIFT_PITCH = 0.7, -- provvisorio

	-- Motore: tono al minimo e a fondo scala.
	MIN_ENGINE_PITCH = 0.6, -- provvisorio
	MAX_ENGINE_PITCH = 1.9, -- provvisorio
	ENGINE_VOLUME = 0.35, -- provvisorio
	-- Silenzio del motore a ogni cambio: lo stacco si sente.
	SHIFT_CUT_SECONDS = 0.07, -- provvisorio
	-- Sul limitatore il motore va a scatti, tante volte al secondo.
	LIMITER_CUTS_PER_SECOND = 14, -- provvisorio
	ENGINE_FADE_SECONDS = 0.8, -- provvisorio
}

return FeedbackConfig

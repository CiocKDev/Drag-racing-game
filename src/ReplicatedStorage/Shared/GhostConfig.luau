--!strict
-- Numeri delle ombre: corse già fatte da altri giocatori, che riempiono i posti vuoti di 1v1 e
-- Multiplayer. Qui si decide quanto sono forti. Distanze in metri, tempi in secondi.

-- Quanto vanno lontano gli avversari rispetto al giocatore, secondo la sua serie: la chiave è il numero
-- di gare perse (negativo) o vinte (positivo) di fila. Oltre i bordi vale l'ultima.
local STREAK_FACTORS: { [number]: number } = {
	[-3] = 0.5, -- provvisorio
	[-2] = 0.65, -- provvisorio
	[-1] = 0.8, -- provvisorio
	[0] = 0.95, -- provvisorio
	[1] = 1.05, -- provvisorio
	[2] = 1.2, -- provvisorio
	[3] = 1.4, -- provvisorio
}

-- Nel Multiplayer gli avversari non sono tutti uguali: ognuno ha la sua parte di quella forza.
local GROUP_SPREAD: { number } = { 1, 0.75, 1.25, 0.9 } -- provvisorio

local GhostConfig = {
	-- Quanto si aspettano giocatori veri nell'1v1. Nel Multiplayer vale il conto alla rovescia.
	WAIT_SECONDS = 5, -- provvisorio
	STREAK_FACTORS = STREAK_FACTORS,
	MAX_STREAK = 3, -- provvisorio
	GROUP_SPREAD = GROUP_SPREAD,
	-- Le prime gare contro altri sono facili, qualunque sia la serie.
	NEWCOMER_RACES = 3, -- provvisorio
	NEWCOMER_FACTOR = 0.5, -- provvisorio
	-- Quanto va lontano, in potenziali della sua auto, chi non ha ancora corse da cui capirlo.
	DEFAULT_SHARE = 0.5, -- provvisorio
	-- Quanto pesa l'ultima corsa sulla bravura del giocatore: il resto sono le precedenti.
	SHARE_UPDATE = 0.3, -- provvisorio

	-- Nella scelta contano i metri e, un po' meno, l'auto: più debole se si facilita, più forte altrimenti.
	CAR_WEIGHT = 0.5, -- provvisorio
	-- Si sorteggia tra le più adatte, per non rivedere sempre la stessa.
	CHOICE_COUNT = 3, -- provvisorio
	-- Oltre questa differenza l'ombra non va bene: meglio aspettare un giocatore vero.
	MAX_MISMATCH = 1.5, -- provvisorio

	-- Corse conservate per ogni auto, una per giocatore, e per quanti giorni.
	RUNS_PER_CAR = 40, -- provvisorio
	MAX_AGE_DAYS = 30, -- provvisorio
	-- Le corse salvate sono divise in gruppi: un server ne usa uno, così i salvataggi non si ostacolano.
	SHARD_COUNT = 5, -- provvisorio
	SYNC_SECONDS = 300, -- provvisorio
}

return GhostConfig

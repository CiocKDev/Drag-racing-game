--!strict
-- Tipi condivisi tra server, client e test.

export type RarityTier = {
	minRarity: number,
	colorHex: string,
}

export type CarData = {
	id: string,
	-- Metri raggiunti con la rarità RaceConfig.RARITY_AT_POTENTIAL.
	potential: number,
	-- Colore del modello provvisorio a blocchi, in esadecimale: i Config non usano tipi di Roblox.
	colorHex: string,
}

export type StartResult = {
	-- La N di "1 su N": più è alta, più l'auto è veloce.
	rarity: number,
	-- false se al verde l'auto non parte: motore bruciato o tasto non premuto. Vale 0 metri.
	hasStarted: boolean,
	-- true se il motore è stato caricato troppo.
	isBurned: boolean,
}

export type Run = {
	targetSpeed: number,
	-- Passi fissi già calcolati dal verde.
	stepCount: number,
	speed: number,
	distance: number,
}

return {}

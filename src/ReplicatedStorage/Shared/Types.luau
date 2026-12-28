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
	-- Secondi che il contagiri impiega a riempirsi, una voce per ogni cambio. Dopo l'ultimo cambio
	-- resta una marcia in più, che non si cambia.
	gearSeconds: { number },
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
	car: CarData,
	hasStarted: boolean,
	-- La rarità unica della corsa: ogni cambio la alza o la abbassa.
	rarity: number,
	-- Marcia inserita, a partire da 1.
	gear: number,
	-- Secondi dal verde a cui è entrata la marcia.
	gearStartSeconds: number,
	targetSpeed: number,
	-- Passi fissi già calcolati dal verde.
	stepCount: number,
	speed: number,
	distance: number,
}

return {}

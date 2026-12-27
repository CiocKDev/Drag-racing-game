--!strict
-- Tipi condivisi tra server, client e test.

export type Judgment = "Perfect" | "Great" | "Good" | "Bad"

export type CarData = {
	id: string,
	-- Metri raggiunti con una corsa perfetta e senza fortuna.
	potential: number,
	-- Colore del modello provvisorio a blocchi, in esadecimale: i Config non usano tipi di Roblox.
	colorHex: string,
}

export type StartResult = {
	judgment: Judgment,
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

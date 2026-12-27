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
	-- Secondi tra il verde e il momento in cui l'auto si muove.
	departDelay: number,
	-- true se il motore è stato caricato troppo: l'auto non parte e la corsa vale 0 metri.
	isBurned: boolean,
	-- true se l'auto è partita da sola, senza che nessuno premesse.
	isAutomatic: boolean,
}

export type Run = {
	departDelay: number,
	targetSpeed: number,
	-- Passi fissi già calcolati dal verde.
	stepCount: number,
	speed: number,
	distance: number,
}

return {}

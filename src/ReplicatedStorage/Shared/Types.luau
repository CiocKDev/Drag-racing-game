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

export type ZoneData = {
	id: string,
	-- Metri, un multiplo di ZoneConfig.MODULE_LENGTH.
	length: number,
	-- Colore dei moduli provvisori, in esadecimale.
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

-- La corsa di un giocatore vista dal server, che è quella ufficiale.
export type Racer = {
	car: CarData,
	greenAt: number,
	-- nil finché la partenza non è decisa.
	run: Run?,
	-- Istante in cui la corsa finisce; vale solo quando run esiste.
	finishAt: number,
}

export type PredictedClick = {
	number: number,
	elapsedSeconds: number,
	-- nil finché il server non risponde.
	rarity: number?,
}

-- La propria corsa vista dal client, che non aspetta le risposte del server per animarla.
export type Prediction = {
	startResult: StartResult,
	isStartConfirmed: boolean,
	clicks: { PredictedClick },
	run: Run,
}

export type RaceState = "Preparing" | "Lights" | "Racing" | "Finished"

-- Contenuto dei remote RaceSetup e RaceResult: una voce per giocatore.
export type RacerSetup = {
	userId: number,
	carId: string,
	lane: number,
}

export type RacerResult = {
	userId: number,
	distance: number,
	-- nil se l'auto non è partita.
	rarity: number?,
}

return {}

--!strict
-- Tipi condivisi tra server, client e test.

export type RarityTier = {
	minRarity: number,
	colorHex: string,
}

-- L'auto provvisoria fatta di blocchi: misure in studs.
export type CarBlocks = {
	accentHex: string,
	width: number,
	height: number,
	length: number,
	cabinHeight: number,
	cabinLength: number,
	-- Quanto l'abitacolo sta più indietro del centro.
	cabinOffset: number,
	wheelDiameter: number,
	-- 0 per non avere l'alettone.
	spoilerHeight: number,
}

-- Il modo di muoversi di un'auto (CarMotion).
export type CarMotionStyle = {
	-- Quanta parte del movimento c'è già a motore acceso e auto ferma, da 0 a 1.
	idleShare: number,
	hopStuds: number,
	hopsPerSecond: number,
	-- Dondolio verso i lati.
	swayDegrees: number,
	-- Alla partenza il muso si alza di tanto, in più balzi.
	launchDegrees: number,
	launchHops: number,
	launchSeconds: number,
}

-- Un'auto come è scritta in CarConfig.
export type CarSpec = {
	id: string,
	-- Monete; 0 per l'auto iniziale.
	price: number,
	-- La fascia, da 1 (Inizio) a 4 (Leggendaria): decide quali eventi rari possono capitare.
	tier: number,
	-- Velocità media, in km/h, che l'auto tiene anche se si sbaglia tutto.
	baseSpeedKmh: number,
	-- Km/h in più che danno una partenza riuscita e ogni cambio azzeccato.
	startSpeedKmh: number,
	shiftSpeedKmh: number,
	-- Secondi che il contagiri impiega a riempirsi, una voce per ogni cambio. Per chi è in ritardo si
	-- accorciano da sole (RaceMath.getGearSeconds). Dopo l'ultimo cambio
	-- resta una marcia in più, che non si cambia.
	gearSeconds: { number },
	-- Colore del modello provvisorio a blocchi, in esadecimale: i Config non usano tipi di Roblox.
	colorHex: string,
	-- Colore delle due scie, diverso per ogni auto.
	trailHex: string,
	motion: CarMotionStyle,
	-- Tono del motore rispetto a quello normale, che vale 1, e quanto tossisce: 0 per niente.
	enginePitch: number,
	-- Il suo motore: una chiave di SoundConfig.ENGINES.
	engineSound: string,
	engineSputter: number,
	blocks: CarBlocks,
}

export type CarData = CarSpec & {
	-- Metri raggiunti con la rarità RaceConfig.RARITY_AT_POTENTIAL: si calcolano dalle statistiche.
	potential: number,
}

-- Livelli comprati di un'auto: id in UpgradeConfig.STAT_IDS -> livello. Se manca vale 0.
export type CarUpgrades = { [string]: number }

-- Un audio di SoundConfig.
export type SoundAsset = {
	id: number,
	-- Il titolo con cui si trova nel Creator Store.
	title: string,
	-- Chi lo concede e a quali condizioni: è spiegato in SoundConfig.
	license: string,
	volume: number,
	-- Tono; 1 se manca.
	pitch: number?,
	-- Secondi da saltare all'inizio e alla fine quando si ripete; se manca si ripete per intero.
	loopMargin: number?,
}

-- Una delle due musiche che si danno il cambio; volume va da 0 a 1.
export type MusicDeck = { name: string?, volume: number }

export type MusicFade = {
	decks: { MusicDeck },
	-- Quale dei due piatti deve sentirsi.
	active: number,
	-- La musica richiesta e da quanto tempo lo è.
	wanted: string?,
	wantedSeconds: number,
}

-- Cielo, luce, particelle, musica e colori della strada di una zona. Colori in esadecimale.
export type ZoneLook = {
	-- Ora del giorno, da 0 a 24.
	clockTime: number,
	-- Sfumatura davanti al cielo di Roblox: colore all'orizzonte, colore in alto e quanto copre, da 0 a 1.
	skyLowHex: string,
	skyHighHex: string,
	skyOpacity: number,
	brightness: number,
	ambientHex: string,
	-- Foschia che copre i palazzi lontani: densità da 0 a 1 e colori vicino e verso l'orizzonte.
	fogDensity: number,
	fogHaze: number,
	fogHex: string,
	fogDecayHex: string,
	bloomIntensity: number,
	-- Particelle nell'aria: colori, grandezza in studs e quanto accelerano verso il basso, in studs al
	-- secondo quadrato. Con un numero negativo salgono, come braci e bolle.
	moteHexes: { string },
	moteSizeStuds: number,
	moteFall: number,
	-- Una chiave di SoundConfig.MUSIC.
	music: string,
	roadHex: string,
	groundHex: string,
	-- Spartitraffico e paletti, luminosi.
	lineHex: string,
	-- Se ci sono, un colore per modulo di strada, a turno, al posto di lineHex.
	lineHexes: { string }?,
}

-- Lo sfondo lontano di una zona: modelli di Assets/ZoneHorizons, a turno, e quello del traguardo in fondo
-- alla strada. skyScale allontana il fondale del cielo, che deve stare dietro a tutto.
export type ZoneHorizon = {
	modules: { string },
	goal: string,
	skyScale: number,
}

-- L'attrazione di una zona: il modello di Assets/ZoneAttractions con l'id della zona. motion è il movimento
-- di AttractionMath; si ripete lungo la zona ogni everyMeters.
export type ZoneAttraction = {
	motion: string,
	seconds: number,
	pauseSeconds: number,
	-- Metri di paesaggio (LandscapeMath): la prima volta e ogni quanto si ripete.
	firstMeter: number,
	everyMeters: number,
	-- A quanti metri dall'auto è la prima, appena entrati nella zona: più è grande, più sta lontana.
	aheadMeters: number,
	-- Nome in SoundConfig.ATTRACTIONS e momenti in cui si sente, da 0 a 1.
	sound: string,
	soundMoments: { number },
}

-- Il portale da cui si entra in una zona. Le misure, uguali per tutti, sono in ZoneConfig.PORTAL.
export type PortalOrnament = "Spikes" | "Balls" | "Cubes"

export type ZonePortal = {
	-- Lati della cornice: 4 è un quadrato, 16 sembra un cerchio. Sempre pari, così i fianchi sono dritti.
	sides: number,
	frameHex: string,
	-- Linea luminosa, velo da attraversare e scritta.
	glowHex: string,
	ornament: PortalOrnament,
	ornamentCount: number,
	ornamentHex: string,
}

-- Un pezzo di portale visto da chi arriva: centro in studs dal centro della strada e dall'asfalto.
export type PortalPiece = {
	role: "Frame" | "Glow" | "Ornament" | "Veil",
	shape: "Block" | "Ball" | "Disc",
	x: number,
	y: number,
	width: number,
	height: number,
	depth: number,
	tiltDegrees: number,
}

export type ZoneData = {
	id: string,
	-- Metri, un multiplo di ZoneConfig.MODULE_LENGTH.
	length: number,
	-- Colore della zona sulla mappa, in esadecimale.
	colorHex: string,
	-- I modelli di Assets/ZoneModules ai lati della strada, uno per modulo, dall'inizio della zona. Se
	-- sono meno dei moduli si ricomincia dal primo.
	modules: { string }?,
	look: ZoneLook,
	-- Senza, oltre i moduli di strada si vede solo il cielo.
	horizon: ZoneHorizon?,
	-- Ogni zona con i suoi moduli deve averla (GDD 6.3).
	attraction: ZoneAttraction?,
	-- La prima zona non ce l'ha: si parte già dentro.
	portal: ZonePortal?,
}

-- Una versione rara di un souvenir si trova con probabilità tra minChance (tutti i cambi sbagliati) e
-- maxChance (tutti azzeccati).
export type SouvenirVersion = "Normal" | "Gold" | "Rainbow"

export type SouvenirVersionData = {
	id: SouvenirVersion,
	minChance: number,
	maxChance: number,
}

export type SouvenirData = {
	id: string,
	-- Un'emoji.
	icon: string,
}

-- Una vernice: si sblocca completando la pagina dell'Album della sua zona. Colori in esadecimale.
export type PaintData = {
	id: string,
	zoneId: string,
	bodyHex: string,
	accentHex: string,
	-- true se i dettagli nel secondo colore si illuminano.
	isGlowing: boolean,
}

-- Il souvenir trovato in una corsa.
export type SouvenirDrop = {
	souvenirId: string,
	version: SouvenirVersion,
	-- Monete date al suo posto se questa versione c'era già; 0 se è nuova.
	duplicateCoins: number,
	-- La vernice sbloccata completando la pagina; nil se non è successo.
	unlockedPaintId: string?,
}

export type LuckEvent = {
	id: string,
	-- Rarità da cui scatta l'evento.
	minRarity: number,
	-- Quota di cambi azzeccati (nella zona verde) che serve, da 0 a 1: con meno è impossibile.
	minHitShare: number,
	-- Fascia minima dell'auto: con le altre l'evento non può capitare.
	minCarTier: number,
	-- Quante volte la distanza normale.
	distanceFactor: number,
	-- Per quanto gira il numero dopo l'ultimo cambio, prima dell'accelerazione. Più lungo del ritardo
	-- massimo di un click: se l'ultimo cambio è automatico il server lo sa solo dopo.
	suspenseSeconds: number,
	-- Durata minima dell'accelerazione: se non ci sta, la corsa finisce un po' più tardi.
	sceneSeconds: number,
	-- Il suono dell'evento, una chiave di SoundConfig.EVENTS; nil se non ne ha.
	sound: string?,
}

-- Esito del momento fortuna deciso dal server, contenuto del remote LuckReveal.
export type LuckResult = {
	eventId: string,
	-- La rarità definitiva: con la scintilla non è quella dei click.
	rarity: number,
	-- Metri a cui finisce la corsa.
	distance: number,
}

-- L'accelerazione dell'evento, in secondi dal verde.
export type LuckBoost = {
	startSeconds: number,
	finishSeconds: number,
	-- Durata della frenata dopo lo scadere.
	brakeSeconds: number,
	-- Metri aggiunti alla corsa normale tra startSeconds e finishSeconds.
	bonusDistance: number,
}

-- Come si presenta una scena: raffica di vento, fiammata, bombole di nitro, razzo o portale.
export type LuckLook = "Gust" | "Fire" | "Nitro" | "Rocket" | "Portal"

-- Il viaggio di un evento molto raro: prima ciò che succede all'auto, poi l'inseguimento, infine l'arrivo.
export type LuckTravel = {
	introSeconds: number,
	landingSeconds: number,
	-- Metri che restano da fare quando l'inseguimento finisce.
	landingMeters: number,
}

-- Cielo, luce e foschia: quelli di una zona, o quelli di un evento molto raro.
export type SkyLook = {
	skyLowHex: string,
	skyHighHex: string,
	skyOpacity: number,
	brightness: number,
	ambientHex: string,
	fogDensity: number,
	fogHaze: number,
	fogHex: string,
	fogDecayHex: string,
	bloomIntensity: number,
}

-- Ciò che si vede nel momento fortuna, evento per evento.
export type LuckScene = {
	-- nil se l'evento non ha una scena sua.
	look: LuckLook?,
	-- Quando si ferma il numero dopo l'ultimo cambio; nil se insieme all'inizio dell'accelerazione.
	landSeconds: number?,
	-- Quanto durano ancora primo piano e rallentatore dopo che il numero si è fermato.
	holdSeconds: number,
	-- In quanto tempo l'auto torna alla posizione ufficiale e la telecamera al suo posto.
	releaseSeconds: number,
	kick: ShiftKick?,
	-- Solo gli eventi molto rari: il viaggio e il cielo che cambia già nella suspense.
	travel: LuckTravel?,
	sky: SkyLook?,
}

-- Gli istanti del momento fortuna di una corsa, in secondi dal verde; infinito se non si sanno ancora.
export type LuckTimeline = {
	shiftSeconds: number,
	-- Il numero si ferma.
	landSeconds: number,
	-- Il rallentatore inizia a finire, e poi è finito del tutto.
	releaseSeconds: number,
	normalSeconds: number,
	sceneStartSeconds: number,
	sceneEndSeconds: number,
	look: LuckLook?,
	-- L'inseguimento ad alta velocità; infinito se l'evento non ce l'ha.
	travelStartSeconds: number,
	travelEndSeconds: number,
	-- Quando la corsa finisce e a quanti metri, decisi dal server.
	finishSeconds: number,
	goalDistance: number,
	landingMeters: number,
	sky: SkyLook?,
}

-- Di quanto un evento sposta l'auto dalla sua corsia: studs e gradi. lift si somma a height: è quanto è
-- sollevata tutta la scena, telecamera compresa.
export type LuckPose = {
	lift: number,
	side: number,
	height: number,
	noseDegrees: number,
	rollDegrees: number,
	turnDegrees: number,
}

-- Il rallentatore di un'auto: da quali metri è iniziato, nil se non c'è, e quanti metri le mancano.
export type SlowMotion = {
	anchor: number?,
	lag: number,
}

-- Com'è riuscito un click. Cambia solo suono ed effetti: per la rarità conta la precisione esatta.
export type ClickQuality = "Miss" | "Good" | "Perfect"

-- Un gradino della scia: vale l'ultimo con minRarity raggiunta.
export type TrailStage = {
	minRarity: number,
	look: "Line" | "Double" | "Flame" | "Rainbow",
	widthStuds: number,
	maxStuds: number,
}

export type ShiftKick = {
	shakeDegrees: number,
	zoomDegrees: number,
}

-- Uno scoppio: secondi dall'inizio della festa e posizione in studs.
export type Firework = {
	seconds: number,
	x: number,
	y: number,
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
	-- Cambi fatti nella zona verde.
	hitCount: number,
	-- Com'è riuscito l'ultimo cambio.
	lastShiftQuality: ClickQuality,
	-- Quanto era vicino al momento esatto: da 0, al bordo della zona verde o fuori, a 1.
	lastShiftCloseness: number,
	-- Quanto è largo il margine del prossimo cambio rispetto al primo, che vale 1.
	shiftEase: number,
	-- Secondi dal verde a cui è entrata la marcia.
	gearStartSeconds: number,
	targetSpeed: number,
	-- Passi fissi già calcolati dal verde.
	stepCount: number,
	speed: number,
	-- Giri da cui si riparte dopo l'ultimo cambio; nil finché si può cambiare.
	finalStartRevs: number?,
	-- Metri della corsa normale, senza quelli dell'evento.
	distance: number,
	-- nil prima del momento fortuna.
	luckBoost: LuckBoost?,
}

-- La corsa di un giocatore vista dal server, che è quella ufficiale.
export type Racer = {
	car: CarData,
	greenAt: number,
	-- nil finché la partenza non è decisa.
	run: Run?,
	isBurned: boolean,
	-- Istante in cui la corsa finisce; vale solo quando run esiste.
	finishAt: number,
	-- nil prima del momento fortuna, e sempre se l'auto non parte.
	luckResult: LuckResult?,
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
	-- nil finché il server non lo rivela.
	luckResult: LuckResult?,
	run: Run,
}

-- Un'ombra: la corsa di un giocatore, registrata per farla correre contro altri. Tempi dal verde.
export type GhostClick = {
	-- 0 per la partenza, come nel remote ClickResult.
	number: number,
	clickSeconds: number,
	-- Quando il server l'ha comunicato: agli altri arriva sempre un po' in ritardo.
	sentSeconds: number,
	rarity: number,
}

export type GhostRun = {
	userId: number,
	name: string,
	carId: string,
	upgrades: CarUpgrades,
	paintId: string,
	clicks: { GhostClick },
	luckResult: LuckResult,
	luckSeconds: number,
	-- os.time() della corsa.
	recordedAt: number,
}

-- L'avversario cercato: quanti metri fa e quanto è forte la sua auto.
export type GhostTarget = {
	distance: number,
	potential: number,
}

export type RaceMode = "Solo" | "Duel" | "Multiplayer"

-- Normal: corse senza eventi rari. Lucky: tutte le altre.
export type RecordKind = "Normal" | "Lucky"

export type RaceState = "Preparing" | "Lights" | "Racing" | "Finished"

-- Contenuto dei remote RaceSetup e RaceResult: una voce per giocatore.
export type RacerSetup = {
	userId: number,
	-- Il nome da mostrare agli altri.
	name: string,
	carId: string,
	upgrades: CarUpgrades,
	-- Vuoto per il colore originale.
	paintId: string,
	lane: number,
	-- Record normale in metri; 0 se non ne ha ancora uno.
	bestDistance: number,
}

export type RacerResult = {
	userId: number,
	-- Posto in classifica, da 1; uguale per chi ha pareggiato.
	place: number,
	isTied: boolean,
	-- true se è uscito prima della fine: è ultimo e la sua distanza vale 0.
	hasLeft: boolean,
	distance: number,
	-- nil se l'auto non è partita, come eventId.
	rarity: number?,
	eventId: string?,
	-- nil anche se le monete non sono state registrate.
	reward: RaceReward?,
	-- nil se non ha battuto nessun record.
	newRecord: RecordKind?,
	-- nil se l'auto non è partita o se non è stato registrato.
	souvenir: SouvenirDrop?,
	-- nil se l'auto non è partita, se la corsa non è stata registrata o se non resta nulla.
	nextGoal: Goal?,
}

-- Il traguardo mostrato a fine corsa.
export type Goal =
	{
		kind: "Zone",
		-- nil se non è mai stata vista: il nome resta una sorpresa.
		zoneId: string?,
		meters: number,
		-- true dopo un evento raro: i metri si contano dal record normale, non da questa corsa.
		isFromRecord: boolean,
	}
	| { kind: "Record", meters: number }
	-- races sono le corse uguali a questa che servono; nil dopo un evento raro, che non si ripete.
	| { kind: "Car", carId: string, missingCoins: number, races: number? }
	| { kind: "Album", zoneId: string, missingCount: number }

-- Una zona sulla mappa: scoperta, vista solo grazie a un evento raro, mai vista.
export type ZoneState = "Discovered" | "Seen" | "Hidden"

-- Monete di una corsa, divise per motivo.
export type RaceReward = {
	distanceCoins: number,
	-- Premio dell'evento raro; 0 se non c'è stato.
	eventCoins: number,
	-- In più per il nuovo record in Solo; 0 se non c'è stato.
	recordCoins: number,
	-- Premi delle zone scoperte con questa corsa; 0 se non ce ne sono.
	zoneCoins: number,
}

-- Risposta dei remote BuyCar, SelectCar, BuyUpgrade e SelectPaint.
export type ShopResult =
	"Done"
	| "AlreadyOwned"
	| "MaxLevel"
	| "NotEnoughCoins"
	| "NotOwned"
	| "PaintLocked"
	| "Unavailable"

-- Dati salvati, e contenuto del remote DataUpdate. Le distanze sono in metri.
export type PlayerData = {
	version: number,
	coins: number,
	ownedCars: { string },
	selectedCar: string,
	-- Id dell'auto -> livelli comprati.
	upgrades: { [string]: CarUpgrades },
	-- Record delle corse senza eventi rari.
	bestDistance: number,
	bestLuckyDistance: number,
	worldEndCount: number,
	wins: number,
	races: number,
	-- Gare contro altri, e quante di fila andate bene (positivo) o male (negativo).
	rankedRaces: number,
	rankedStreak: number,
	-- Quanto va lontano di solito, in potenziali dell'auto usata; 0 se non si sa ancora.
	averageShare: number,
	-- Zone di cui si è già avuto il premio: i loro numeri, nell'ordine di ZoneConfig.
	zonesDiscovered: { number },
	tutorialDone: boolean,
	-- Id del souvenir -> versioni trovate.
	souvenirs: { [string]: { string } },
	paints: { string },
	-- Vuoto per il colore originale.
	selectedPaint: string,
	boxLastClaim: number,
	-- Id della missione -> progresso.
	missions: { [string]: number },
	dailyGift: { lastDay: number, count: number },
	settings: { music: number, sfx: number, reducedMotion: boolean, quality: string },
}

-- Dove sta la telecamera e che punto guarda, in studs.
export type CameraShot = {
	x: number,
	y: number,
	z: number,
	lookX: number,
	lookY: number,
	lookZ: number,
}

return {}

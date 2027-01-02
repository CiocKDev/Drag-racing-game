--!strict
-- Tutti i testi mostrati ai giocatori.

local Types = require("./Types")

-- La chiave è l'id in ZoneConfig.
local ZONE_NAMES: { [string]: string } = {
	NeonCity = "CITTÀ AL NEON",
	TropicalBeach = "SPIAGGIA TROPICALE",
	DesertCanyon = "CANYON DEL DESERTO",
	IceZone = "ZONA DEL GHIACCIO",
	LavaZone = "ZONA DELLA LAVA",
	CandyWorld = "MONDO DELLE CARAMELLE",
	DinosaurJungle = "GIUNGLA DEI DINOSAURI",
	UnderwaterAbyss = "ABISSO SOTTOMARINO",
	CyberCity = "CYBER CITTÀ",
	OuterSpace = "SPAZIO",
	RainbowVoid = "VUOTO ARCOBALENO",
}

-- La zona come punto d'arrivo, dopo "Ti mancano 40 metri".
local ZONE_DESTINATIONS: { [string]: string } = {
	NeonCity = "alla Città al Neon",
	TropicalBeach = "alla Spiaggia Tropicale",
	DesertCanyon = "al Canyon del Deserto",
	IceZone = "alla Zona del Ghiaccio",
	LavaZone = "alla Zona della Lava",
	CandyWorld = "al Mondo delle Caramelle",
	DinosaurJungle = "alla Giungla dei Dinosauri",
	UnderwaterAbyss = "all'Abisso Sottomarino",
	CyberCity = "alla Cyber Città",
	OuterSpace = "allo Spazio",
	RainbowVoid = "al Vuoto Arcobaleno",
}

-- Insegne ai lati della strada: la chiave è l'attributo SignText nei modelli di Assets/ZoneModules.
local SCENERY_SIGNS: { [string]: string } = {
	City = "CITTÀ AL NEON",
	Garage = "OFFICINA",
	Tires = "GOMME",
	Tower = "N\nE\nO\nN",
	Turbo = "TURBO",
	Noodles = "SPAGHETTI",
	Arcade = "SALA GIOCHI",
	Hotel = "HOTEL",
	Karaoke = "KARAOKE",
	Night = "APERTO DI NOTTE",
	Go = "VAI!",
	Drift = "DRIFT",
	Radio = "RADIO NOTTE",
	Smoothies = "FRULLATI",
	IceCream = "GELATI",
	Boats = "BARCHE",
	CoconutBar = "BAR COCCO",
	SurfShop = "SURF",
	Tacos = "TACOS",
}

-- La chiave è l'id in CarConfig.
local CAR_NAMES: { [string]: string } = {
	Rusty = "RUSTY",
	Bubble = "BUBBLE",
	Bassline = "BASSLINE",
	Zigzag = "ZIGZAG",
	NeonKitsune = "NEON KITSUNE",
	Frostbite = "FROSTBITE",
	Hothead = "HOTHEAD",
	SugarRush = "SUGAR RUSH",
	RaptorX = "RAPTOR X",
	DeepDrift = "DEEP DRIFT",
	Glitch = "GLITCH",
	NovaPrime = "NOVA PRIME",
}

-- La chiave è l'id in ContainerConfig.
local CONTAINER_NAMES: { [string]: string } = {
	Street = "STRADA",
	Sport = "SPORT",
	Legendary = "LEGGENDARIO",
}

-- In ordine di fascia, da CarData.tier.
local TIER_NAMES: { string } = { "INIZIO", "MEDIA", "ALTA", "LEGGENDARIA" }

-- La chiave è l'id in UpgradeConfig.
local STAT_NAMES: { [string]: string } = {
	BaseSpeed = "VELOCITÀ BASE",
	StartSpeed = "PARTENZA",
	ShiftSpeed = "CAMBIO MARCIA",
}

-- Perché il server ha rifiutato una richiesta del garage.
local SHOP_MESSAGES: { [string]: string } = {
	AlreadyOwned = "Questa auto è già tua!",
	MaxLevel = "È già al massimo!",
	NotEnoughCoins = "Non hai abbastanza monete!",
	NotOwned = "Prima devi comprarla!",
	PaintLocked = "Prima completa la sua pagina dell'Album!",
	Unavailable = "Non ci siamo riusciti: riprova tra poco!",
}

-- La chiave è l'id in LuckConfig. Senza evento non si scrive nulla.
local EVENT_NAMES: { [string]: string } = {
	Tailwind = "VENTO A FAVORE!",
	SuperTurbo = "SUPER TURBO!",
	MegaNitro = "MEGA NITRO!",
	AbyssWave = "ONDA ABISSALE!",
	SystemError = "ERRORE DI SISTEMA!",
	Supernova = "SUPERNOVA!",
	CrazyRocket = "RAZZO IMPAZZITO!",
	CosmicPortal = "PORTALE COSMICO!",
	WorldEnd = "FINE DEL MONDO!",
}

-- La chiave è l'id in SouvenirConfig.
local SOUVENIR_NAMES: { [string]: string } = {
	ToyTaxi = "Taxi giocattolo",
	GlowHeadphones = "Cuffie luminose",
	MiniTrafficLight = "Semaforo in miniatura",
	RubberHotDog = "Hot dog di gomma",
	SingingShell = "Conchiglia canterina",
	CoconutCup = "Cocco da bere",
	RubberCrab = "Granchio di gomma",
	PocketPalm = "Palma tascabile",
	MiniCactus = "Cactus in miniatura",
	GlassScorpion = "Scorpione di vetro",
	WindupCamel = "Cammello a molla",
	AncientVase = "Vaso antico",
	RubberPenguin = "Pinguino di gomma",
	PocketSnowman = "Pupazzo di neve tascabile",
	FingerSkis = "Sci per le dita",
	WarmGlove = "Guanto caldissimo",
	MiniVolcano = "Vulcano in miniatura",
	BottledFlame = "Fiamma in bottiglia",
	LavaDragon = "Draghetto di lava",
	HotEgg = "Uovo bollente",
	GiantLollipop = "Lecca-lecca gigante",
	BouncyDonut = "Ciambella rimbalzina",
	MusicCupcake = "Dolcetto musicale",
	EndlessCandy = "Caramella infinita",
	PlushRex = "T-Rex di peluche",
	InflatableLongneck = "Dinosauro gonfiabile",
	AncientBone = "Osso antico",
	GiantFern = "Felce gigante",
	PlushOctopus = "Polpo di peluche",
	RoundPuffer = "Pesce palla",
	SunkenAnchor = "Ancora affondata",
	AbyssTrident = "Tridente degli abissi",
	PocketRobot = "Robot tascabile",
	PixelMonster = "Mostriciattolo di pixel",
	LostDisk = "Dischetto perduto",
	EndlessBattery = "Batteria infinita",
	ToyRocket = "Razzo giocattolo",
	RubberAlien = "Alieno di gomma",
	MoonPiece = "Pezzo di luna",
	MiniSaucer = "Disco volante in miniatura",
	BottledRainbow = "Arcobaleno in bottiglia",
	TinyUnicorn = "Unicorno minuscolo",
	VoidCrown = "Corona del vuoto",
	LastStar = "Ultima stella",
}

-- La chiave è l'id in SouvenirConfig.PAINTS.
local PAINT_NAMES: { [string]: string } = {
	NeonGlow = "Luci al neon",
	LagoonWave = "Laguna",
	SunsetDune = "Duna al tramonto",
	PolarFrost = "Gelo polare",
	MoltenLava = "Lava fusa",
	BubbleGum = "Gomma da masticare",
	DinoScales = "Squame di dinosauro",
	DeepAbyss = "Blu abisso",
	CyberPulse = "Impulso cyber",
	StarDust = "Polvere di stelle",
	VoidPearl = "Perla del vuoto",
}

-- La chiave è Types.SouvenirVersion, dalla più comune alla più rara.
local SOUVENIR_VERSIONS = { "Normal", "Gold", "Rainbow" }
local SOUVENIR_VERSION_NAMES: { [string]: string } = {
	Normal = "Normale",
	Gold = "Oro",
	Rainbow = "Arcobaleno",
}

-- La chiave è Types.RaceMode.
local MODE_NAMES: { [string]: string } = {
	Solo = "SOLO",
	Duel = "1v1",
	Multiplayer = "MULTIPLAYER",
}

local Texts = {
	ALBUM = "ALBUM",
	BURNED_START = "MOTORE BRUCIATO!",
	MAX_LEVEL = "MASSIMO",
	MISSED_START = "NON SEI PARTITO!",
	BUY = "COMPRA",
	CAR_NAMES = CAR_NAMES,
	CAR_IN_USE = "IN USO",
	CAR_OWNED = "TUA",
	CONTAINERS = "CONTAINER",
	CONTAINER_HINT = "Dentro c'è una sola di queste auto",
	CONTAINER_NAMES = CONTAINER_NAMES,
	DRAW = "PAREGGIO!",
	KEEP_WATCHING = "CONTINUA A GUARDARE",
	LEAVE_QUEUE = "ESCI",
	LOOK_INSIDE = "GUARDA",
	LOSS = "SCONFITTA!",
	LOSS_NO_COINS = "Niente monete per chi perde",
	PLAYER_LEFT = "uscito",
	QUEUE_SEARCHING = "Cerco un avversario...",
	PRIVATE_INVITE = "INVITA AMICI",
	PRIVATE_SEND_INVITES = "INVITA",
	PRIVATE_JOIN = "UNISCITI",
	PRIVATE_START = "AVVIA",
	PRIVATE_PICK = "Scegli da 1 a 4 amici da invitare",
	PRIVATE_NOBODY = "Non c'è nessun altro nel server",
	PRIVATE_NEED_TWO = "Servono almeno due giocatori per partire",
	PRIVATE_INVALID = "Non si è potuta creare la gara tra amici",
	WIN = "VITTORIA!",
	DATA_LOADING = "Carico i tuoi dati...",
	DATA_NOT_LOADED = "Non riusciamo a caricare i tuoi dati. Le tue monete sono al sicuro: rientra tra poco!",
	DATA_SESSION_ENDED = "Il gioco è stato aperto da un'altra parte o il server si è chiuso. Rientra per continuare!",
	EVENT_NAMES = EVENT_NAMES,
	FRIENDS = "AMICI",
	GARAGE = "GARAGE",
	MAP = "MAPPA",
	MODE_NAMES = MODE_NAMES,
	NEW_RECORD = "NUOVO RECORD!",
	NEW_LUCKY_RECORD = "NUOVO RECORD FORTUNATO!",
	PAINTS = "VERNICI",
	PAINT_HINT = "Si sbloccano completando l'Album",
	PAINT_NAMES = PAINT_NAMES,
	PAINT_ORIGINAL = "Originale",
	PAINT_UNLOCKED = "VERNICE SBLOCCATA!",
	RACE_READY = "Premi al momento giusto e tieni premuto fino al verde!",
	RACE_FINISHED = "TEMPO SCADUTO!",
	RECORD = "RECORD",
	REPLAY = "RIGIOCA",
	SETTINGS = "OPZIONI",
	TO_LOBBY = "VAI ALLA LOBBY",
	SELECT = "SCEGLI",
	SHOP_MESSAGES = SHOP_MESSAGES,
	SOUVENIR_MISSING = "???",
	SOUVENIR_NAMES = SOUVENIR_NAMES,
	SOUVENIR_NEW = "NUOVO SOUVENIR!",
	STAT_NAMES = STAT_NAMES,
	TEST_DRIVE_FINISHED = "PROVA FINITA",
	TIER_NAMES = TIER_NAMES,
	UPGRADE = "POTENZIA",
	UPGRADES = "POTENZIAMENTI",
	ZONE_DESTINATIONS = ZONE_DESTINATIONS,
	SCENERY_SIGNS = SCENERY_SIGNS,
	ARRIVALS_TITLE = "ARRIVATI ALLA FINE DELLA STRADA",
	ARRIVALS_EMPTY = "Ancora nessuno: sarai tu il primo?",
	ZONE_DISCOVERED = "SCOPERTA!",
	ZONE_HIDDEN = "?",
	ZONE_HIDDEN_NAME = "ZONA MISTERIOSA",
	ZONE_NAMES = ZONE_NAMES,
}

-- I nomi di chi è arrivato in fondo alla strada.
function Texts.formatArrivals(names: { string }): string
	return if #names > 0 then table.concat(names, "  ★  ") else Texts.ARRIVALS_EMPTY
end

-- Un'auto di prova può non avere ancora un nome.
function Texts.getCarName(carId: string): string
	return CAR_NAMES[carId] or carId
end

function Texts.getContainerName(containerId: string): string
	return CONTAINER_NAMES[containerId] or containerId
end

function Texts.formatPercent(percent: number): string
	return `{percent}%`
end

function Texts.formatHoldToBuy(price: number): string
	return `TIENI PREMUTO: {Texts.formatCoins(price)}`
end

-- Un'auto del container che si ha già.
function Texts.formatOwnedInContainer(duplicateCoins: number): string
	return `{Texts.CAR_OWNED}: se esce +{Texts.formatCoins(duplicateCoins)}`
end

-- Che cosa c'era nel container; duplicateCoins è 0 se l'auto è nuova.
function Texts.formatContainerCar(carId: string, duplicateCoins: number): string
	local name = Texts.getCarName(carId)
	if duplicateCoins > 0 then
		return `{name}: ce l'hai già! +{Texts.formatCoins(duplicateCoins)}`
	end
	return `Hai trovato {name}! Ti aspetta nel garage`
end

-- Per una schermata che non c'è ancora.
function Texts.formatComingSoon(name: string): string
	return `{name}: arriva presto!`
end

-- Una riga della classifica di fine gara.
function Texts.formatStanding(
	place: number,
	name: string,
	distance: number,
	hasLeft: boolean
): string
	local score = if hasLeft then Texts.PLAYER_LEFT else Texts.formatDistance(distance)
	return `{place}. {name}  {score}`
end

-- Il posto in classifica nel Multiplayer, dal secondo in giù.
function Texts.formatPlace(place: number): string
	return `{place}° POSTO!`
end

function Texts.formatPaidPlaces(paidPlaces: number): string
	return `Monete solo ai primi {paidPlaces}`
end

-- In coda per il Multiplayer, finché non si raggiunge il minimo.
function Texts.formatWaitingRacers(racerCount: number, minRacers: number): string
	return `Aspetto altri piloti: {racerCount} su {minRacers}`
end

-- Chi c'è nella gara tra amici; a chi non è ancora dentro si dice che è stato invitato.
function Texts.formatPrivateRace(names: { string }, isMember: boolean): string
	local list = table.concat(names, ", ")
	if isMember then
		return `Gara tra amici: {list}`
	end
	return `Ti hanno invitato a una gara tra amici: {list}`
end

-- In coda per il Multiplayer, quando il gruppo sta per partire.
function Texts.formatGroupStart(secondsLeft: number, racerCount: number, maxRacers: number): string
	return `Si parte tra {secondsLeft}! Piloti: {racerCount} su {maxRacers}`
end

function Texts.formatWatching(name: string): string
	return `Stai guardando {name}`
end

-- La scena di un evento molto raro di un avversario. eventId è l'id in LuckConfig.
function Texts.formatWatchingEvent(name: string, eventId: string): string
	return `{name}: {EVENT_NAMES[eventId] or ""}`
end

function Texts.formatOpponentLeft(name: string): string
	return `{name} è uscito dalla gara!`
end

-- isHidden: la zona non è mai stata vista.
function Texts.getZoneName(zoneId: string, isHidden: boolean): string
	return if isHidden then Texts.ZONE_HIDDEN_NAME else ZONE_NAMES[zoneId]
end

function Texts.formatDistance(distance: number): string
	return `{math.round(distance)} m`
end

-- Il cartello sulla strada.
function Texts.formatRecord(distance: number): string
	return `{Texts.RECORD} {Texts.formatDistance(distance)}`
end

-- Con i punti delle migliaia, per esempio "12.093".
local function formatInteger(value: number): string
	local digits = string.format("%d", math.floor(value))
	local reversed = string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")
	return (string.gsub(string.reverse(reversed), "^%.", ""))
end

-- Per esempio "1 su 12.093".
function Texts.formatRarity(rarity: number): string
	return `1 su {formatInteger(rarity)}`
end

function Texts.formatCoins(coins: number): string
	return `{formatInteger(coins)} monete`
end

-- Quando si sceglie o si compra un'auto.
function Texts.formatCarChosen(carId: string): string
	return `Ora guidi {Texts.getCarName(carId)}!`
end

function Texts.formatMissingCoins(coins: number): string
	return if coins == 1 then "Ti manca 1 moneta" else `Ti mancano {Texts.formatCoins(coins)}`
end

-- Le tre statistiche in una riga, in km/h.
function Texts.formatStats(car: Types.CarData): string
	return `Base {car.baseSpeedKmh}   Partenza +{car.startSpeedKmh}   Cambio +{car.shiftSpeedKmh}`
end

-- Quanto cambia una statistica con il prossimo livello; nextValue è nil al livello massimo.
function Texts.formatStatChange(statId: string, value: number, nextValue: number?): string
	local change = if nextValue then `{value} > {nextValue}` else tostring(value)
	return `{STAT_NAMES[statId]}: {change} km/h`
end

function Texts.formatUpgradeDone(statId: string): string
	return `{STAT_NAMES[statId]} potenziata!`
end

-- I metri di una buona corsa con quest'auto.
function Texts.formatPotential(potential: number): string
	return `Una buona corsa: {formatInteger(potential)} m`
end

-- Gli eventi che non tutte le auto possono avere; vuoto se l'auto non ne ha.
function Texts.formatSpecialEvents(eventIds: { string }): string
	if #eventIds == 0 then
		return ""
	end
	local names = {}
	for _, eventId in eventIds do
		table.insert(names, EVENT_NAMES[eventId] or eventId)
	end
	return `Può avere: {table.concat(names, "  ")}`
end

-- Da dove vengono le monete di una corsa.
function Texts.formatRewardDetail(reward: Types.RaceReward): string
	local detail = `Distanza +{formatInteger(reward.distanceCoins)}`
	if reward.eventCoins > 0 then
		detail ..= `\nEvento raro +{formatInteger(reward.eventCoins)}`
	end
	if reward.recordCoins > 0 then
		detail ..= `\nNuovo record +{formatInteger(reward.recordCoins)}`
	end
	if reward.zoneCoins > 0 then
		detail ..= `\nNuova zona +{formatInteger(reward.zoneCoins)}`
	end
	return detail
end

local function formatMissingMeters(meters: number): string
	return if meters == 1 then "Ti manca 1 metro" else `Ti mancano {formatInteger(meters)} metri`
end

-- Il traguardo più vicino, a fine corsa.
function Texts.formatGoal(goal: Types.Goal): string
	if goal.kind == "Zone" then
		local destination = if goal.zoneId
			then ZONE_DESTINATIONS[goal.zoneId]
			else "alla prossima zona"
		if goal.isFromRecord then
			local unit = if goal.meters == 1 then "metro" else "metri"
			return `Porta il tuo record {formatInteger(goal.meters)} {unit} più avanti e arrivi {destination}`
		end
		return `{formatMissingMeters(goal.meters)} {destination}`
	elseif goal.kind == "Record" then
		return `{formatMissingMeters(goal.meters)} per battere il tuo record`
	elseif goal.kind == "Car" then
		local carName = Texts.getCarName(goal.carId)
		if not goal.races then
			return `{Texts.formatMissingCoins(goal.missingCoins)} per {carName}`
		end
		local unit = if goal.races == 1 then "corsa" else "corse"
		return `Ancora {formatInteger(goal.races)} {unit} come questa per {carName}`
	end
	local missing = if goal.missingCount == 1
		then "Ti manca 1 souvenir"
		else `Ti mancano {goal.missingCount} souvenir`
	return `{missing} per completare la pagina {ZONE_NAMES[goal.zoneId]}`
end

function Texts.formatMapTitle(discoveredCount: number, zoneCount: number): string
	return `{Texts.MAP}: {Texts.formatFoundCount(discoveredCount, zoneCount)}`
end

function Texts.formatZoneStart(zoneStart: number): string
	return `da {formatInteger(zoneStart)} m`
end

-- Il premio di una zona vista ma non ancora conquistata.
function Texts.formatZoneReward(coins: number): string
	return `In palio {Texts.formatCoins(coins)}`
end

-- Per esempio "Pinguino di gomma (Oro)".
function Texts.formatSouvenir(souvenir: Types.SouvenirDrop): string
	local name = SOUVENIR_NAMES[souvenir.souvenirId]
	if souvenir.version == "Normal" then
		return name
	end
	return `{name} ({SOUVENIR_VERSION_NAMES[souvenir.version]})`
end

function Texts.formatDuplicate(coins: number): string
	return `Doppione: +{Texts.formatCoins(coins)}`
end

-- Le versioni trovate di un souvenir, sempre nello stesso ordine; vuoto se manca.
function Texts.formatSouvenirVersions(foundVersions: { string }): string
	local names = {}
	for _, version in SOUVENIR_VERSIONS do
		if table.find(foundVersions, version) then
			table.insert(names, SOUVENIR_VERSION_NAMES[version])
		end
	end
	return table.concat(names, "  ")
end

function Texts.formatFoundCount(foundCount: number, totalCount: number): string
	return `{foundCount} su {totalCount}`
end

-- Quanto manca alla vernice della pagina, o che c'è già.
function Texts.formatPageProgress(
	foundCount: number,
	totalCount: number,
	paintId: string,
	isUnlocked: boolean
): string
	local progress = Texts.formatFoundCount(foundCount, totalCount)
	local label = if isUnlocked then "Vernice sbloccata" else "In premio la vernice"
	return `{progress}   {label}: {PAINT_NAMES[paintId]}`
end

-- Vuoto per il colore originale.
function Texts.getPaintName(paintId: string): string
	return PAINT_NAMES[paintId] or Texts.PAINT_ORIGINAL
end

function Texts.formatPaintChosen(paintId: string): string
	return `Vernice: {Texts.getPaintName(paintId)}!`
end

-- isHidden: la zona non è mai stata vista, quindi non se ne dice il nome.
function Texts.formatPaintLocked(zoneId: string, isHidden: boolean): string
	if isHidden then
		return "Completa la pagina di una zona ancora misteriosa!"
	end
	return `Completa la pagina {ZONE_NAMES[zoneId]} dell'Album!`
end

function Texts.formatAlbumTitle(foundCount: number, totalCount: number): string
	return `{Texts.ALBUM}: {Texts.formatFoundCount(foundCount, totalCount)}`
end

function Texts.formatTimeLeft(secondsLeft: number): string
	return string.format("%.1f s", secondsLeft)
end

return Texts

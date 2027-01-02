--!strict
-- Conduce le gare ufficiali: stati, controllo dei click, fortuna, classifica e premi. In una gara c'è un
-- concorrente per giocatore: uno in Solo, due nell'1v1, un gruppo nel Multiplayer. Contro altri, i posti vuoti li
-- riempiono le ombre: corse già fatte, di cui si rimandano i messaggi con gli stessi tempi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AlbumService = require(script.Parent.AlbumService)
local DataService = require(script.Parent.DataService)
local FriendRaceRules = require(ReplicatedStorage.Shared.FriendRaceRules)
local GhostRun = require(ReplicatedStorage.Shared.GhostRun)
local GhostService = require(script.Parent.GhostService)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local MessageLimiter = require(script.Parent.MessageLimiter)
local NextGoal = require(ReplicatedStorage.Shared.NextGoal)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local RewardConfig = require(ReplicatedStorage.Shared.RewardConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local Remotes = ReplicatedStorage.Remotes

type Entry = {
	player: Player,
	car: Types.CarData,
	-- Ha finito di caricare.
	isReady: boolean,
	-- Ha lasciato il server.
	hasLeft: boolean,
	-- La sua corsa è finita: la classifica aspetta gli altri.
	isFinished: boolean,
	-- nil finché non è deciso l'istante del verde.
	racer: Types.Racer?,
	setup: Types.RacerSetup,
	-- Partenza e cambi accettati: a fine gara diventano un'ombra.
	clicks: { Types.GhostClick },
	luckSeconds: number,
}

type GhostEntry = {
	ghost: Types.GhostRun,
	isFinished: boolean,
}

type Race = {
	id: number,
	mode: Types.RaceMode,
	entries: { Entry },
	ghosts: { GhostEntry },
	state: Types.RaceState,
	-- Gara tra amici: paga solo chi vince, e le vittorie contro la stessa compagnia fanno calare il premio.
	isPrivate: boolean,
}

-- Estratta solo quando arriva un click valido: nessun client può conoscerla prima.
local random = Random.new()
-- Le gare non ancora finite, per id.
local races: { [number]: Race } = {}
-- La gara in cui ogni giocatore è impegnato. Chi non parte si libera subito, anche se la gara continua.
local playerRaces: { [Player]: Race } = {}
-- Solo in Studio: l'evento scelto con i tasti di prova per la prossima fortuna.
local forcedEventIds: { [Player]: string } = {}
local lastRaceId = 0
-- Vittorie in gare tra amici, per chiave di compagnia (vedi FriendRaceRules.getRivalryKey). Non si salvano:
-- ripartono da zero con il server.
local friendWins: { [string]: number } = {}

local RaceService = {}

local function getRace(player: Player, raceId: unknown): (Race?, Entry?)
	local race = playerRaces[player]
	if race and race.id == raceId then
		for _, entry in race.entries do
			if entry.player == player then
				return race, entry
			end
		end
	end
	return nil, nil
end

-- Manda un messaggio a chi è ancora nel server, anche se la sua corsa è finita.
local function sendToRace(race: Race, remote: RemoteEvent, ...: any) -- any: ogni remote ha i suoi valori
	for _, entry in race.entries do
		if not entry.hasLeft then
			remote:FireClient(entry.player, race.id, ...)
		end
	end
end

local function freePlayer(race: Race, player: Player)
	if playerRaces[player] == race then
		playerRaces[player] = nil
	end
end

-- Chi ha vinto contro chi: la compagnia è gli altri concorrenti della gara.
local function getRivalryKey(race: Race, entry: Entry): string
	local opponentIds: { number } = {}
	for _, other in race.entries do
		if other ~= entry then
			table.insert(opponentIds, other.player.UserId)
		end
	end
	return FriendRaceRules.getRivalryKey(entry.player.UserId, opponentIds)
end

-- Quanto vale il risultato. Nelle gare tra amici conta quante volte si è già battuta la stessa compagnia.
local function getResultFactor(race: Race, entry: Entry, place: number, isTied: boolean): number
	if race.isPrivate then
		local previousWins = friendWins[getRivalryKey(race, entry)] or 0
		return RewardConfig.getPrivateResultFactor(place, isTied, previousWins)
	end
	return RewardConfig.getResultFactor(race.mode, place, #race.entries + #race.ghosts, isTied)
end

-- Dà le monete della corsa, scopre le zone e aggiorna il record. nil se l'auto non è partita o se non
-- si è potuto registrare nulla.
local function giveReward(
	race: Race,
	entry: Entry,
	run: Types.Run,
	luckResult: Types.LuckResult,
	place: number,
	isTied: boolean
): (Types.RaceReward?, Types.RecordKind?)
	local eventId, distance = luckResult.eventId, luckResult.distance
	-- run.distance non comprende i metri dell'evento.
	local reward = RewardConfig.getRaceReward(
		entry.car,
		eventId,
		run.distance,
		distance,
		getResultFactor(race, entry, place, isTied)
	)
	-- Vanno chiesti prima di registrare la corsa, che cambia record e zone scoperte.
	local data = DataService.getData(entry.player)
	local newRecord = if data then PlayerData.getNewRecord(data, eventId, distance) else nil
	if newRecord == "Normal" and race.mode == "Solo" then
		reward.recordCoins = RewardConfig.getRecordCoins(distance)
	end
	-- Spettano anche a chi perde: non dipendono dal risultato.
	if data then
		for _, zoneIndex in PlayerData.getNewZones(data, eventId, distance) do
			reward.zoneCoins += RewardConfig.getZoneCoins(ZoneConfig.getZoneStart(zoneIndex))
		end
	end
	local isWin = race.mode ~= "Solo" and place == 1 and not isTied
	if not DataService.addRace(entry.player, reward, eventId, distance, isWin) then
		return nil, nil
	end
	return reward, newRecord
end

-- Aggiorna ciò da cui dipende la forza delle prossime ombre. Nel Multiplayer va bene un posto che paga.
local function updateForm(
	race: Race,
	entry: Entry,
	luckResult: Types.LuckResult,
	result: Types.RacerResult
)
	local isGoodResult: boolean? = nil
	if race.mode == "Multiplayer" then
		isGoodResult = result.place <= RewardConfig.getPaidPlaces(#race.entries + #race.ghosts)
	elseif race.mode == "Duel" and not result.isTied then
		isGoodResult = result.place == 1
	end
	DataService.changeData(entry.player, function(data: Types.PlayerData)
		PlayerData.addForm(data, entry.car, luckResult, isGoodResult)
		return true
	end)
end

local function recordGhost(entry: Entry, luckResult: Types.LuckResult)
	local setup = entry.setup
	GhostService.addRun({
		userId = setup.userId,
		name = setup.name,
		carId = setup.carId,
		upgrades = setup.upgrades,
		paintId = setup.paintId,
		clicks = entry.clicks,
		luckResult = luckResult,
		luckSeconds = entry.luckSeconds,
		recordedAt = os.time(),
	})
end

-- Aggiunge al risultato di chi è partito monete, record, souvenir e traguardo.
local function givePrizes(race: Race, entry: Entry, result: Types.RacerResult)
	local run = if entry.racer then entry.racer.run else nil
	local luckResult = if entry.racer then entry.racer.luckResult else nil
	-- Senza momento fortuna l'auto non è partita.
	if entry.hasLeft or not run or not luckResult then
		return
	end
	result.reward, result.newRecord =
		giveReward(race, entry, run, luckResult, result.place, result.isTied)
	if race.isPrivate and result.place == 1 and not result.isTied and result.reward then
		local key = getRivalryKey(race, entry)
		friendWins[key] = (friendWins[key] or 0) + 1
	end
	result.souvenir = AlbumService.giveSouvenir(
		entry.player,
		entry.car,
		luckResult.distance,
		RaceMath.getBestHitShare(run)
	)
	updateForm(race, entry, luckResult, result)
	recordGhost(entry, luckResult)
	-- Per ultimo: monete, zone e Album sono già quelli dopo la corsa.
	local data = DataService.getData(entry.player)
	if data and result.reward then
		result.nextGoal = NextGoal.getNextGoal(
			data,
			luckResult.eventId,
			luckResult.distance,
			result.reward.distanceCoins
		)
	end
end

local function finishRace(race: Race)
	race.state = "Finished"
	races[race.id] = nil
	local results: { Types.RacerResult } = {}
	for index, entry in race.entries do
		freePlayer(race, entry.player)
		local luckResult = if entry.racer and not entry.hasLeft then entry.racer.luckResult else nil
		results[index] = {
			userId = entry.player.UserId,
			place = 1,
			isTied = false,
			hasLeft = entry.hasLeft,
			distance = if luckResult then luckResult.distance else 0,
			rarity = if luckResult then luckResult.rarity else nil,
			eventId = if luckResult then luckResult.eventId else nil,
		}
	end
	for _, ghostEntry in race.ghosts do
		local ghost = ghostEntry.ghost
		table.insert(results, {
			userId = ghost.userId,
			place = 1,
			isTied = false,
			hasLeft = false,
			distance = ghost.luckResult.distance,
			rarity = ghost.luckResult.rarity,
			eventId = ghost.luckResult.eventId,
		})
	end
	-- Prima tutti i posti, poi i premi.
	for index, result in results do
		result.place, result.isTied = RaceRules.getPlace(results, index)
	end
	for index, entry in race.entries do
		local result = results[index]
		givePrizes(race, entry, result)
	end
	table.sort(results, function(first: Types.RacerResult, second: Types.RacerResult): boolean
		return first.place < second.place
	end)
	sendToRace(race, Remotes.RaceResult, results)
end

-- La gara finisce quando hanno finito tutti quelli che ci sono ancora, ombre comprese; subito se non c'è
-- più nessun giocatore.
local function finishIfDone(race: Race)
	if race.state == "Finished" then
		return
	end
	local hasPlayers = false
	for _, entry in race.entries do
		if not entry.hasLeft then
			hasPlayers = true
			if not entry.isFinished then
				return
			end
		end
	end
	for _, ghostEntry in race.ghosts do
		if hasPlayers and not ghostEntry.isFinished then
			return
		end
	end
	finishRace(race)
end

local function scheduleFinish(race: Race, entry: Entry, racer: Types.Racer)
	task.delay(racer.finishAt - workspace:GetServerTimeNow(), function()
		entry.isFinished = true
		-- Chi ha tagliato il traguardo è libero subito: la fortuna è già stata rivelata a metà corsa,
		-- e restare in gara finché gli altri non finiscono bloccava le gare tra amici.
		freePlayer(race, entry.player)
		finishIfDone(race)
	end)
end

-- Estrae la fortuna solo adesso, a cambi finiti: prima nessuno può conoscerla.
local function revealLuck(race: Race, entry: Entry, racer: Types.Racer)
	local forcedEventId = forcedEventIds[entry.player]
	local luckResult =
		RaceRules.decideLuck(racer, random:NextNumber(), random:NextNumber(), forcedEventId)
	if not luckResult then
		return
	end
	forcedEventIds[entry.player] = nil
	entry.luckSeconds = workspace:GetServerTimeNow() - racer.greenAt
	sendToRace(race, Remotes.LuckReveal, entry.player.UserId, luckResult)
	scheduleFinish(race, entry, racer)
end

-- Va richiamata a ogni cambio: se la marcia è ancora la stessa quando la rarità diventa definitiva,
-- non sono arrivati altri click.
local function scheduleLuck(race: Race, entry: Entry, racer: Types.Racer, run: Types.Run)
	local gear = run.gear
	task.delay(RaceRules.getLuckDueAt(racer) - workspace:GetServerTimeNow(), function()
		if not entry.hasLeft and run.gear == gear then
			revealLuck(race, entry, racer)
		end
	end)
end

local function recordClick(
	entry: Entry,
	racer: Types.Racer,
	clickNumber: number,
	clickedAt: number,
	rarity: number
)
	table.insert(entry.clicks, {
		number = clickNumber,
		clickSeconds = clickedAt - racer.greenAt,
		sentSeconds = workspace:GetServerTimeNow() - racer.greenAt,
		rarity = rarity,
	})
end

-- La partenza è decisa: la comunica a tutti. Chi non parte finisce subito, gli altri dopo la fortuna.
local function onStartDecided(race: Race, entry: Entry, racer: Types.Racer, pressedAt: number)
	local run = racer.run
	if not run then
		return
	end
	sendToRace(
		race,
		Remotes.ClickResult,
		entry.player.UserId,
		0,
		pressedAt,
		if run.hasStarted then run.rarity else nil,
		racer.isBurned
	)
	if run.hasStarted then
		recordClick(entry, racer, 0, pressedAt, run.rarity)
		scheduleLuck(race, entry, racer, run)
	else
		scheduleFinish(race, entry, racer)
	end
end

-- Rimanda ciò che il server disse di quella corsa: per i client è un avversario come gli altri.
local function playGhost(race: Race, ghostEntry: GhostEntry, greenAt: number)
	local ghost = ghostEntry.ghost
	local function schedule(seconds: number, callback: () -> ())
		task.delay(greenAt + seconds - workspace:GetServerTimeNow(), function()
			if race.state ~= "Finished" then
				callback()
			end
		end)
	end
	for _, click in ghost.clicks do
		schedule(click.sentSeconds, function()
			sendToRace(
				race,
				Remotes.ClickResult,
				ghost.userId,
				click.number,
				greenAt + click.clickSeconds,
				click.rarity
			)
		end)
	end
	schedule(ghost.luckSeconds, function()
		sendToRace(race, Remotes.LuckReveal, ghost.userId, ghost.luckResult)
	end)
	schedule(GhostRun.getFinishSeconds(ghost), function()
		ghostEntry.isFinished = true
		finishIfDone(race)
	end)
end

local function startLights(race: Race)
	if race.state ~= "Preparing" then
		return
	end
	race.state = "Lights"
	local secondsToGreen = RaceConfig.READY_SECONDS
		+ RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS
	local greenAt = workspace:GetServerTimeNow() + secondsToGreen
	for _, entry in race.entries do
		entry.racer = RaceRules.newRacer(entry.car, greenAt)
	end
	sendToRace(race, Remotes.RaceStart, greenAt)
	for _, ghostEntry in race.ghosts do
		playGhost(race, ghostEntry, greenAt)
	end

	task.delay(secondsToGreen, function()
		if race.state == "Lights" then
			race.state = "Racing"
		end
	end)
	-- Chi non ha premuto non manda nulla: passato il ritardo massimo, la partenza è mancata.
	task.delay(secondsToGreen + RaceConfig.MAX_CLICK_DELAY_SECONDS, function()
		for _, entry in race.entries do
			local racer = entry.racer
			if racer and not racer.run and not entry.hasLeft then
				RaceRules.missStart(racer)
				onStartDecided(race, entry, racer, greenAt)
			end
		end
	end)
end

-- Il semaforo parte quando tutti quelli che ci sono ancora hanno caricato.
local function startLightsIfReady(race: Race)
	for _, entry in race.entries do
		if not entry.isReady and not entry.hasLeft then
			return
		end
	end
	startLights(race)
end

-- true se il giocatore può iniziare una gara: non ne sta correndo un'altra e i suoi dati sono pronti.
function RaceService.canRace(player: Player): boolean
	return playerRaces[player] == nil and DataService.getData(player) ~= nil
end

-- Prepara una gara tra questi giocatori e queste ombre. Non fa nulla se uno di loro non può correre.
-- isPrivate: gara tra amici, senza ombre.
function RaceService.startRace(
	mode: Types.RaceMode,
	players: { Player },
	ghosts: { Types.GhostRun }?,
	isPrivate: boolean?
)
	local ghostRuns = ghosts or {}
	local racerCount = #players + #ghostRuns
	-- Altrimenti chi corre contro le ombre sarebbe sempre nella prima corsia.
	local laneShift = random:NextInteger(0, racerCount - 1)
	local function getLane(index: number): number
		return RaceMath.getRacerLane((index - 1 + laneShift) % racerCount + 1, racerCount)
	end
	local entries: { Entry } = {}
	local setups: { Types.RacerSetup } = {}
	for index, player in players do
		local data = DataService.getData(player)
		if not data or playerRaces[player] then
			return
		end
		local car = PlayerData.getSelectedCar(data)
		-- Copia: chi potenzia l'auto durante la corsa non cambia quella in gara.
		local upgrades = table.clone(PlayerData.getUpgrades(data, car.id))
		local setup: Types.RacerSetup = {
			userId = player.UserId,
			name = player.DisplayName,
			carId = car.id,
			upgrades = upgrades,
			paintId = PlayerData.getSelectedPaint(data),
			lane = getLane(index),
			bestDistance = data.bestDistance,
		}
		setups[index] = setup
		entries[index] = {
			player = player,
			car = UpgradeConfig.getUpgradedCar(car, upgrades),
			isReady = false,
			hasLeft = false,
			isFinished = false,
			racer = nil,
			setup = setup,
			clicks = {},
			luckSeconds = 0,
		}
	end
	local ghostEntries: { GhostEntry } = {}
	for index, ghost in ghostRuns do
		ghostEntries[index] = { ghost = ghost, isFinished = false }
		table.insert(setups, {
			userId = ghost.userId,
			name = ghost.name,
			carId = ghost.carId,
			upgrades = ghost.upgrades,
			paintId = ghost.paintId,
			lane = getLane(#players + index),
			bestDistance = 0,
		})
	end
	lastRaceId += 1
	local race: Race = {
		id = lastRaceId,
		mode = mode,
		entries = entries,
		ghosts = ghostEntries,
		state = "Preparing",
		isPrivate = isPrivate == true,
	}
	races[race.id] = race
	for _, player in players do
		playerRaces[player] = race
	end
	sendToRace(race, Remotes.RaceSetup, setups, mode)
	task.delay(RaceConfig.READY_TIMEOUT_SECONDS, startLights, race)
end

local function onRaceReady(player: Player, raceId: unknown)
	if not MessageLimiter.canSend(player) then
		return
	end
	local race, entry = getRace(player, raceId)
	if race and entry then
		entry.isReady = true
		startLightsIfReady(race)
	end
end

-- Il click 0 è la partenza, con pressione e rilascio; gli altri sono i cambi marcia.
local function onClickReceived(
	player: Player,
	raceId: unknown,
	clickNumber: unknown,
	clickedAt: unknown,
	releasedAt: unknown
)
	if not MessageLimiter.canSend(player) then
		return
	end
	local race, entry = getRace(player, raceId)
	local racer = if entry then entry.racer else nil
	if
		not race
		or not entry
		or not racer
		or type(clickNumber) ~= "number"
		or type(clickedAt) ~= "number"
	then
		return
	end
	local now = workspace:GetServerTimeNow()
	if clickNumber == 0 then
		if RaceRules.submitStart(racer, clickedAt, releasedAt, now, random:NextNumber()) then
			onStartDecided(race, entry, racer, clickedAt)
		end
		return
	end
	local run = racer.run
	local previousGear = if run then run.gear else 0
	if run and RaceRules.submitShift(racer, clickNumber, clickedAt, now, random:NextNumber()) then
		recordClick(entry, racer, clickNumber, clickedAt, run.rarity)
		sendToRace(race, Remotes.ClickResult, player.UserId, clickNumber, clickedAt, run.rarity)
	else
		-- Il rifiuto va detto solo a chi ha cliccato: ha già cambiato marcia e deve tornare indietro.
		Remotes.ClickResult:FireClient(player, race.id, player.UserId, clickNumber, clickedAt, nil)
	end
	-- Anche un click rifiutato può aver fatto scattare un cambio automatico.
	if run and run.gear ~= previousGear then
		scheduleLuck(race, entry, racer, run)
	end
end

-- Prova degli eventi, solo in Studio.
local function onForceEvent(player: Player, eventId: unknown)
	if
		MessageLimiter.canSend(player)
		and type(eventId) == "string"
		and LuckConfig.getEvent(eventId)
	then
		forcedEventIds[player] = eventId
		print(`Prova: il prossimo momento fortuna sarà {eventId}`)
	end
end

local function onPlayerRemoving(player: Player)
	-- Chi non è partito può aver già iniziato un'altra gara: si cerca in tutte.
	for _, race in table.clone(races) do
		for _, entry in race.entries do
			if entry.player == player then
				entry.hasLeft = true
				if race.state == "Preparing" then
					startLightsIfReady(race)
				end
				finishIfDone(race)
			end
		end
	end
	playerRaces[player] = nil
	forcedEventIds[player] = nil
end

function RaceService.init()
	Remotes.RaceReady.OnServerEvent:Connect(onRaceReady)
	Remotes.Click.OnServerEvent:Connect(onClickReceived)
	if RunService:IsStudio() then
		Remotes.ForceEvent.OnServerEvent:Connect(onForceEvent)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

return RaceService

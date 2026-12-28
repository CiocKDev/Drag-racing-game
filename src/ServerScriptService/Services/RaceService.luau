--!strict
-- Conduce la gara ufficiale: stati, controllo dei click, fortuna e risultato. Per ora solo in Solo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local DataService = require(script.Parent.DataService)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local RewardConfig = require(ReplicatedStorage.Shared.RewardConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

type Race = {
	id: number,
	player: Player,
	car: Types.CarData,
	state: Types.RaceState,
	-- nil finché non è deciso l'istante del verde.
	racer: Types.Racer?,
}

type MessageWindow = {
	startedAt: number,
	count: number,
}

-- Estratta solo quando arriva un click valido: nessun client può conoscerla prima.
local random = Random.new()
local races: { [Player]: Race } = {}
local messageWindows: { [Player]: MessageWindow } = {}
-- Solo in Studio: l'evento scelto con i tasti di prova per la prossima fortuna.
local forcedEventIds: { [Player]: string } = {}
local lastRaceId = 0

local RaceService = {}

-- Chi manda troppi messaggi viene ignorato fino al secondo successivo.
local function canSendMessage(player: Player): boolean
	local now = os.clock()
	local window = messageWindows[player]
	if not window or now - window.startedAt >= 1 then
		window = { startedAt = now, count = 0 }
		messageWindows[player] = window
	end
	window.count += 1
	return window.count <= RaceConfig.MAX_MESSAGES_PER_SECOND
end

local function getRace(player: Player, raceId: unknown): Race?
	local race = races[player]
	return if race and race.id == raceId then race else nil
end

-- Dà le monete della corsa e aggiorna il record. nil se l'auto non è partita o se non si è potuto
-- registrare nulla.
local function giveReward(
	race: Race,
	run: Types.Run,
	luckResult: Types.LuckResult?
): (Types.RaceReward?, Types.RecordKind?)
	if not luckResult then
		return nil, nil
	end
	local eventId, distance = luckResult.eventId, luckResult.distance
	-- run.distance non comprende i metri dell'evento.
	local reward = RewardConfig.getRaceReward(
		race.car,
		eventId,
		run.distance,
		distance,
		RewardConfig.getResultFactor("Solo", 1, 1)
	)
	-- Va chiesto prima di registrare la corsa, che cambia il record.
	local data = DataService.getData(race.player)
	local newRecord = if data then PlayerData.getNewRecord(data, eventId, distance) else nil
	if newRecord == "Normal" then
		reward.recordCoins = RewardConfig.getRecordCoins(distance)
	end
	if not DataService.addRace(race.player, reward, eventId, distance) then
		return nil, nil
	end
	return reward, newRecord
end

local function finishRace(race: Race, racer: Types.Racer)
	local run = racer.run
	if race.state == "Finished" or not run then
		return
	end
	race.state = "Finished"
	races[race.player] = nil
	local luckResult = racer.luckResult
	local reward, newRecord = giveReward(race, run, luckResult)
	local results: { Types.RacerResult } = {
		{
			userId = race.player.UserId,
			distance = if luckResult then luckResult.distance else 0,
			rarity = if luckResult then luckResult.rarity else nil,
			eventId = if luckResult then luckResult.eventId else nil,
			reward = reward,
			newRecord = newRecord,
		},
	}
	Remotes.RaceResult:FireClient(race.player, race.id, results)
end

local function scheduleFinish(race: Race, racer: Types.Racer)
	task.delay(racer.finishAt - workspace:GetServerTimeNow(), finishRace, race, racer)
end

-- Estrae la fortuna solo adesso, a cambi finiti: prima nessuno può conoscerla.
local function revealLuck(race: Race, racer: Types.Racer)
	local forcedEventId = forcedEventIds[race.player]
	local luckResult =
		RaceRules.decideLuck(racer, random:NextNumber(), random:NextNumber(), forcedEventId)
	if not luckResult then
		return
	end
	forcedEventIds[race.player] = nil
	race.state = "Luck"
	Remotes.LuckReveal:FireClient(race.player, race.id, race.player.UserId, luckResult)
	scheduleFinish(race, racer)
end

-- Va richiamata a ogni cambio: se la marcia è ancora la stessa quando la rarità diventa definitiva,
-- non sono arrivati altri click.
local function scheduleLuck(race: Race, racer: Types.Racer, run: Types.Run)
	local gear = run.gear
	task.delay(RaceRules.getLuckDueAt(racer) - workspace:GetServerTimeNow(), function()
		if race.state ~= "Finished" and run.gear == gear then
			revealLuck(race, racer)
		end
	end)
end

-- La partenza è decisa: la comunica. Chi non parte finisce subito, gli altri dopo la fortuna.
local function onStartDecided(race: Race, racer: Types.Racer, pressedAt: number)
	local run = racer.run
	local rarity = if run and run.hasStarted then run.rarity else nil
	Remotes.ClickResult:FireClient(race.player, race.id, race.player.UserId, 0, pressedAt, rarity)
	if run and run.hasStarted then
		scheduleLuck(race, racer, run)
	else
		scheduleFinish(race, racer)
	end
end

local function startLights(race: Race)
	if race.state ~= "Preparing" then
		return
	end
	race.state = "Lights"
	local secondsToGreen = RaceConfig.READY_SECONDS
		+ RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS
	local greenAt = workspace:GetServerTimeNow() + secondsToGreen
	local racer = RaceRules.newRacer(race.car, greenAt)
	race.racer = racer
	Remotes.RaceStart:FireClient(race.player, race.id, greenAt)

	task.delay(secondsToGreen, function()
		if race.state == "Lights" then
			race.state = "Racing"
		end
	end)
	-- Chi non ha premuto non manda nulla: passato il ritardo massimo, la partenza è mancata.
	task.delay(secondsToGreen + RaceConfig.MAX_CLICK_DELAY_SECONDS, function()
		if race.state ~= "Finished" and not racer.run then
			RaceRules.missStart(racer)
			onStartDecided(race, racer, greenAt)
		end
	end)
end

-- Provvisorio: dal punto 2.4 le code, Solo compreso, passano a QueueService.
local function onJoinQueue(player: Player, mode: unknown)
	if not canSendMessage(player) or mode ~= "Solo" then
		return
	end
	-- Mentre si aspettano i dati può arrivare un'altra richiesta: le gare si controllano dopo.
	if not DataService.waitForData(player) or races[player] then
		return
	end
	local data = DataService.getData(player)
	if not data then
		return
	end
	lastRaceId += 1
	local race: Race = {
		id = lastRaceId,
		player = player,
		car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID],
		state = "Preparing",
		racer = nil,
	}
	races[player] = race
	local setups: { Types.RacerSetup } = {
		{
			userId = player.UserId,
			carId = race.car.id,
			lane = RaceMath.getCenterLane(),
			bestDistance = data.bestDistance,
		},
	}
	Remotes.RaceSetup:FireClient(player, race.id, setups)
	task.delay(RaceConfig.READY_TIMEOUT_SECONDS, startLights, race)
end

local function onRaceReady(player: Player, raceId: unknown)
	local race = if canSendMessage(player) then getRace(player, raceId) else nil
	if race then
		startLights(race)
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
	local race = if canSendMessage(player) then getRace(player, raceId) else nil
	local racer = if race then race.racer else nil
	if not race or not racer or type(clickNumber) ~= "number" or type(clickedAt) ~= "number" then
		return
	end
	local now = workspace:GetServerTimeNow()
	if clickNumber == 0 then
		if RaceRules.submitStart(racer, clickedAt, releasedAt, now, random:NextNumber()) then
			onStartDecided(race, racer, clickedAt)
		end
		return
	end
	local run = racer.run
	local previousGear = if run then run.gear else 0
	local isValid = RaceRules.submitShift(racer, clickNumber, clickedAt, now, random:NextNumber())
	-- Anche il rifiuto va detto: il client ha già cambiato marcia e deve tornare indietro.
	Remotes.ClickResult:FireClient(
		player,
		race.id,
		player.UserId,
		clickNumber,
		clickedAt,
		if isValid and run then run.rarity else nil
	)
	-- Anche un click rifiutato può aver fatto scattare un cambio automatico.
	if run and run.gear ~= previousGear then
		scheduleLuck(race, racer, run)
	end
end

-- Prova degli eventi, solo in Studio.
local function onForceEvent(player: Player, eventId: unknown)
	if canSendMessage(player) and type(eventId) == "string" and LuckConfig.getEvent(eventId) then
		forcedEventIds[player] = eventId
		print(`Prova: il prossimo momento fortuna sarà {eventId}`)
	end
end

local function onPlayerRemoving(player: Player)
	local race = races[player]
	if race then
		race.state = "Finished"
	end
	races[player] = nil
	messageWindows[player] = nil
	forcedEventIds[player] = nil
end

function RaceService.init()
	Remotes.JoinQueue.OnServerEvent:Connect(onJoinQueue)
	Remotes.RaceReady.OnServerEvent:Connect(onRaceReady)
	Remotes.Click.OnServerEvent:Connect(onClickReceived)
	if RunService:IsStudio() then
		Remotes.ForceEvent.OnServerEvent:Connect(onForceEvent)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

return RaceService

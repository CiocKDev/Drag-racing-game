--!strict
-- Le code: riceve chi attraversa un arco o preme RIGIOCA e fa partire la sua gara. In Solo si parte
-- subito, nell'1v1 appena si è in due, nel Multiplayer dopo un conto alla rovescia o a gruppo pieno. Se
-- mancano giocatori veri, dopo una breve attesa i posti vuoti li riempiono le ombre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local FriendRaceRules = require(ReplicatedStorage.Shared.FriendRaceRules)
local GhostConfig = require(ReplicatedStorage.Shared.GhostConfig)
local GhostService = require(script.Parent.GhostService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceService = require(script.Parent.RaceService)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

local DUEL_RACER_COUNT = 2

-- La modalità chiesta per ultima, finché la gara non parte: chi cambia idea mentre i suoi dati si
-- caricano non deve trovarsi in coda lo stesso.
local requestedModes: { [Player]: string } = {}
-- Distingue ogni richiesta dalle precedenti dello stesso giocatore.
local requestNumbers: { [Player]: number } = {}
local lastRequestNumber = 0
-- In ordine di arrivo.
local duelQueue: { Player } = {}
local multiplayerQueue: { Player } = {}
-- Quando parte il gruppo Multiplayer; nil se si aspettano ancora giocatori.
local groupStartAt: number? = nil
-- Distingue il conto alla rovescia in corso da quelli annullati.
local countdownNumber = 0

local QueueService = {}

local function removeFrom(queue: { Player }, player: Player): boolean
	local place = table.find(queue, player)
	if place then
		table.remove(queue, place)
	end
	return place ~= nil
end

-- Fa partire i primi della coda, che devono bastare, con queste ombre.
local function startFirst(
	mode: Types.RaceMode,
	queue: { Player },
	racerCount: number,
	ghosts: { Types.GhostRun }?
)
	local racers = table.move(queue, 1, racerCount, 1, {})
	for _, player in racers do
		requestedModes[player] = nil
		removeFrom(queue, player)
	end
	RaceService.startRace(mode, racers, ghosts)
end

-- Toglie chi non può più correre, per esempio perché i suoi dati non sono più aperti qui: non deve
-- bloccare gli altri.
local function removeUnable(queue: { Player })
	for _, player in table.clone(queue) do
		if not RaceService.canRace(player) then
			requestedModes[player] = nil
			removeFrom(queue, player)
		end
	end
end

local function startDuels()
	removeUnable(duelQueue)
	while #duelQueue >= DUEL_RACER_COUNT do
		startFirst("Duel", duelQueue, DUEL_RACER_COUNT)
	end
end

-- Se nessuno arriva in tempo, l'avversario è un'ombra. Se non ce n'è una adatta si continua ad aspettare.
local function waitForDuel(player: Player, requestNumber: number)
	task.delay(GhostConfig.WAIT_SECONDS, function()
		if requestNumbers[player] ~= requestNumber or not table.find(duelQueue, player) then
			return
		end
		removeUnable(duelQueue)
		if not table.find(duelQueue, player) then
			return
		end
		local ghosts = GhostService.getGhosts({ player }, 1)
		if #ghosts == 1 then
			-- In coda c'è solo lui: con un altro la gara sarebbe già partita.
			startFirst("Duel", duelQueue, 1, ghosts)
		else
			waitForDuel(player, requestNumber)
		end
	end)
end

local function getGroupGhosts(): { Types.GhostRun }
	return GhostService.getGhosts(
		multiplayerQueue,
		RaceConfig.MULTIPLAYER_MAX_RACERS - #multiplayerQueue
	)
end

-- true se tra giocatori veri e ombre si può partire.
local function canStartGroup(): boolean
	return #multiplayerQueue >= RaceConfig.MULTIPLAYER_MIN_RACERS
		or #multiplayerQueue + #getGroupGhosts() >= RaceConfig.MULTIPLAYER_MIN_RACERS
end

local function cancelCountdown()
	countdownNumber += 1
	groupStartAt = nil
end

local updateMultiplayer: () -> ()

local function startCountdown()
	cancelCountdown()
	groupStartAt = workspace:GetServerTimeNow() + RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS
	local number = countdownNumber
	task.delay(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS, function()
		if number ~= countdownNumber then
			return
		end
		cancelCountdown()
		removeUnable(multiplayerQueue)
		local ghosts = getGroupGhosts()
		if #multiplayerQueue + #ghosts >= RaceConfig.MULTIPLAYER_MIN_RACERS then
			startFirst("Multiplayer", multiplayerQueue, #multiplayerQueue, ghosts)
		end
		updateMultiplayer()
	end)
end

-- Le ombre adatte possono arrivare più tardi: finché il conto non parte si ricontrolla.
local function retryLater()
	local number = countdownNumber
	task.delay(GhostConfig.WAIT_SECONDS, function()
		if number == countdownNumber then
			updateMultiplayer()
		end
	end)
end

-- Va chiamata ogni volta che la coda cambia: avvia o annulla il conto e lo dice a chi aspetta.
function updateMultiplayer()
	removeUnable(multiplayerQueue)
	if #multiplayerQueue >= RaceConfig.MULTIPLAYER_MAX_RACERS then
		cancelCountdown()
		startFirst("Multiplayer", multiplayerQueue, RaceConfig.MULTIPLAYER_MAX_RACERS)
	end
	if #multiplayerQueue == 0 then
		cancelCountdown()
	elseif not canStartGroup() then
		cancelCountdown()
		retryLater()
	elseif not groupStartAt then
		startCountdown()
	end
	for _, player in multiplayerQueue do
		Remotes.QueueUpdate:FireClient(player, #multiplayerQueue, groupStartAt)
	end
end

-- Gara tra amici in attesa di partire. Si apre con gli inviti di chi la crea; entra solo chi è invitato.
type PrivateRace = {
	id: number,
	host: Player,
	invitedUserIds: { [number]: boolean },
	-- In ordine di arrivo: chi l'ha creata è il primo.
	members: { Player },
}

local privateRaces: { [number]: PrivateRace } = {}
local lastPrivateRaceId = 0

local function getMemberNames(privateRace: PrivateRace): { string }
	local names: { string } = {}
	for index, member in privateRace.members do
		names[index] = member.DisplayName
	end
	return names
end

-- Dice a chi è nella gara come sta, e a chi è invitato e c'è già (non ancora dentro) che può entrare.
local function updatePrivateRace(privateRace: PrivateRace)
	local names = getMemberNames(privateRace)
	for _, member in privateRace.members do
		Remotes.PrivateRaceUpdate:FireClient(
			member,
			privateRace.id,
			names,
			true,
			member == privateRace.host
		)
	end
	for _, player in Players:GetPlayers() do
		if
			privateRace.invitedUserIds[player.UserId]
			and not table.find(privateRace.members, player)
		then
			Remotes.PrivateRaceUpdate:FireClient(player, privateRace.id, names, false, false)
		end
	end
end

-- Chiude la gara: chi era dentro o invitato non la vede più e può giocare altrove.
local function closePrivateRace(privateRace: PrivateRace, leaving: Player?)
	privateRaces[privateRace.id] = nil
	for _, member in privateRace.members do
		if member ~= leaving then
			Remotes.PrivateRaceUpdate:FireClient(member, nil, {}, false, false)
		end
	end
	for _, player in Players:GetPlayers() do
		if
			player ~= leaving
			and privateRace.invitedUserIds[player.UserId]
			and not table.find(privateRace.members, player)
		then
			Remotes.PrivateRaceUpdate:FireClient(player, nil, {}, false, false)
		end
	end
end

-- Con 0 va bene il primo invito ricevuto: chi arriva da un invito di Roblox non conosce ancora l'id.
local function findInvitedRace(player: Player, raceId: number): PrivateRace?
	for _, privateRace in privateRaces do
		if
			(raceId == 0 or privateRace.id == raceId) and privateRace.invitedUserIds[player.UserId]
		then
			return privateRace
		end
	end
	return nil
end

-- Chi lascia una gara tra amici: se l'ha creata lei, la gara si chiude e gli altri sono liberi.
local function leavePrivateRace(player: Player)
	for _, privateRace in table.clone(privateRaces) do
		if privateRace.host == player then
			closePrivateRace(privateRace, player)
		elseif removeFrom(privateRace.members, player) then
			updatePrivateRace(privateRace)
		end
	end
end

local function leaveQueue(player: Player)
	requestedModes[player] = nil
	requestNumbers[player] = nil
	leavePrivateRace(player)
	removeFrom(duelQueue, player)
	if removeFrom(multiplayerQueue, player) then
		updateMultiplayer()
	end
end

local function onJoinQueue(player: Player, mode: unknown)
	if
		not MessageLimiter.canSend(player)
		or (mode ~= "Solo" and mode ~= "Duel" and mode ~= "Multiplayer")
	then
		return
	end
	if requestedModes[player] == mode then
		return
	end
	-- Si aspetta una gara sola per volta.
	leaveQueue(player)
	requestedModes[player] = mode
	local hasData = DataService.waitForData(player)
	if requestedModes[player] ~= mode then
		return
	end
	if not hasData or not RaceService.canRace(player) then
		leaveQueue(player)
	elseif mode == "Solo" then
		leaveQueue(player)
		RaceService.startRace("Solo", { player })
	elseif mode == "Duel" and not table.find(duelQueue, player) then
		table.insert(duelQueue, player)
		startDuels()
		lastRequestNumber += 1
		requestNumbers[player] = lastRequestNumber
		waitForDuel(player, lastRequestNumber)
	elseif mode == "Multiplayer" and not table.find(multiplayerQueue, player) then
		table.insert(multiplayerQueue, player)
		updateMultiplayer()
	end
end

local function onLeaveQueue(player: Player)
	if MessageLimiter.canSend(player) then
		leaveQueue(player)
	end
end

-- Crea una gara tra amici con questi invitati e restituisce il suo id; nil se non si può.
local function onCreatePrivateRace(player: Player, invitedUserIds: unknown): number?
	if not MessageLimiter.canSend(player) or not RaceService.canRace(player) then
		return nil
	end
	local invites = FriendRaceRules.getValidInvites(invitedUserIds, player.UserId)
	if not invites then
		return nil
	end
	-- Chi crea una gara lascia la coda e la gara che aveva.
	leaveQueue(player)
	lastPrivateRaceId += 1
	local invited: { [number]: boolean } = {}
	for _, userId in invites do
		invited[userId] = true
	end
	local privateRace: PrivateRace = {
		id = lastPrivateRaceId,
		host = player,
		invitedUserIds = invited,
		members = { player },
	}
	privateRaces[privateRace.id] = privateRace
	updatePrivateRace(privateRace)
	return privateRace.id
end

-- Entra in una gara tra amici a cui si è invitati (raceId 0: qualunque invito). Restituisce se ci è entrato.
local function onJoinPrivateRace(player: Player, raceId: unknown): boolean
	if
		not MessageLimiter.canSend(player)
		or type(raceId) ~= "number"
		or not RaceService.canRace(player)
	then
		return false
	end
	local privateRace = findInvitedRace(player, raceId)
	if
		not privateRace
		or table.find(privateRace.members, player)
		or #privateRace.members >= RaceConfig.MULTIPLAYER_MAX_RACERS
	then
		return false
	end
	leaveQueue(player)
	table.insert(privateRace.members, player)
	updatePrivateRace(privateRace)
	return true
end

-- Solo chi ha creato la gara può farla partire, con almeno due giocatori: chi non può correre esce.
local function onStartPrivateRace(player: Player, raceId: unknown): boolean
	if not MessageLimiter.canSend(player) or type(raceId) ~= "number" then
		return false
	end
	local privateRace = privateRaces[raceId]
	if not privateRace or privateRace.host ~= player then
		return false
	end
	removeUnable(privateRace.members)
	if not FriendRaceRules.canStart(#privateRace.members) then
		updatePrivateRace(privateRace)
		return false
	end
	local racers = table.clone(privateRace.members)
	-- Due giocatori fanno un 1v1, di più un Multiplayer.
	local mode: Types.RaceMode = if #racers == DUEL_RACER_COUNT then "Duel" else "Multiplayer"
	closePrivateRace(privateRace)
	RaceService.startRace(mode, racers, nil, true)
	return true
end

function QueueService.init()
	Remotes.CreatePrivateRace.OnServerInvoke = onCreatePrivateRace
	Remotes.JoinPrivateRace.OnServerInvoke = onJoinPrivateRace
	Remotes.StartPrivateRace.OnServerInvoke = onStartPrivateRace
	Remotes.JoinQueue.OnServerEvent:Connect(onJoinQueue)
	Remotes.LeaveQueue.OnServerEvent:Connect(onLeaveQueue)
	Players.PlayerRemoving:Connect(leaveQueue)
end

return QueueService

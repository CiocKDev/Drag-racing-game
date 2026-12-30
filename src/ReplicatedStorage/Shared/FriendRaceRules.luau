--!strict
-- Regole pure delle gare tra amici: chi si può invitare, quando si può partire e quale compagnia conta
-- per il premio che cala. Modulo puro: lo usano QueueService, RaceService e i test.

local RaceConfig = require("./RaceConfig")

local FriendRaceRules = {}

-- Quanti giocatori si possono far partire: chi crea la gara più al massimo gli invitati.
FriendRaceRules.MIN_RACERS = 2
FriendRaceRules.MAX_INVITES = RaceConfig.MULTIPLAYER_MAX_RACERS - 1

-- Il valore preso da remoto è valido solo se è una lista di id utente interi, positivi, diversi tra loro,
-- diversi da chi invita e in numero giusto. Altrimenti nil: niente invito parziale.
function FriendRaceRules.getValidInvites(value: unknown, hostUserId: number): { number }?
	if type(value) ~= "table" then
		return nil
	end
	local list = value :: { [any]: any } -- any: il valore arriva dal client, lo si controlla qui
	local invites: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, userId in list do
		if
			type(userId) ~= "number"
			or userId ~= userId
			or userId <= 0
			or math.floor(userId) ~= userId
			or userId == hostUserId
			or seen[userId]
		then
			return nil
		end
		seen[userId] = true
		table.insert(invites, userId)
	end
	if #invites == 0 or #invites > FriendRaceRules.MAX_INVITES then
		return nil
	end
	return invites
end

-- Una gara può partire con questo numero di giocatori veri.
function FriendRaceRules.canStart(racerCount: number): boolean
	return racerCount >= FriendRaceRules.MIN_RACERS
end

-- Chi ha vinto e la compagnia battuta, in ordine: la stessa compagnia dà sempre la stessa chiave.
function FriendRaceRules.getRivalryKey(winnerUserId: number, opponentUserIds: { number }): string
	local sorted = table.clone(opponentUserIds)
	table.sort(sorted)
	local parts: { string } = {}
	for index, userId in sorted do
		parts[index] = tostring(userId)
	end
	return `{winnerUserId}:{table.concat(parts, ",")}`
end

return FriendRaceRules

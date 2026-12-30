-- Controlla le gare tra amici: chi si può invitare, quando si parte e quale compagnia conta per il premio.

local FriendRaceRules = require("../src/ReplicatedStorage/Shared/FriendRaceRules")

return {
	["si invitano da uno a quattro amici, interi, diversi tra loro e da chi invita"] = function()
		assert(FriendRaceRules.getValidInvites({ 2002 }, 1001) ~= nil, "un amico basta")
		assert(
			#FriendRaceRules.getValidInvites({ 2002, 2003, 2004, 2005 }, 1001) == 4,
			"quattro sì"
		)
		assert(
			FriendRaceRules.getValidInvites({ 2002, 2003, 2004, 2005, 2006 }, 1001) == nil,
			"cinque no"
		)
		assert(FriendRaceRules.getValidInvites({}, 1001) == nil, "nessun invitato no")
		assert(FriendRaceRules.getValidInvites({ 1001 }, 1001) == nil, "non ci si invita da soli")
		assert(FriendRaceRules.getValidInvites({ 2002, 2002 }, 1001) == nil, "niente doppioni")
		assert(FriendRaceRules.getValidInvites("2002", 1001) == nil, "deve essere una lista")
		assert(FriendRaceRules.getValidInvites({ 2002.5 }, 1001) == nil, "niente decimali")
		assert(FriendRaceRules.getValidInvites({ -3 }, 1001) == nil, "niente id negativi")
		assert(FriendRaceRules.getValidInvites({ 0 / 0 }, 1001) == nil, "niente NaN")
		assert(FriendRaceRules.getValidInvites({ "2002" }, 1001) == nil, "niente testi")
		assert(
			FriendRaceRules.getValidInvites({ 2002, "bad" }, 1001) == nil,
			"una voce cattiva rifiuta tutto"
		)
	end,

	["la gara parte da due giocatori veri"] = function()
		assert(not FriendRaceRules.canStart(1), "da soli no")
		assert(FriendRaceRules.canStart(2), "in due sì")
	end,

	["la stessa compagnia dà sempre la stessa chiave, in qualunque ordine"] = function()
		local first = FriendRaceRules.getRivalryKey(1001, { 2003, 2002 })
		local second = FriendRaceRules.getRivalryKey(1001, { 2002, 2003 })
		assert(first == second, `{first} e {second} devono coincidere`)
		assert(
			FriendRaceRules.getRivalryKey(2002, { 1001 })
				~= FriendRaceRules.getRivalryKey(1001, { 2002 }),
			"chi vince conta"
		)
		assert(
			FriendRaceRules.getRivalryKey(1001, { 2002 })
				~= FriendRaceRules.getRivalryKey(1001, { 2003 }),
			"due persone diverse, due chiavi"
		)
	end,
}

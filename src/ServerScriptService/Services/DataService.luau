--!strict
-- Carica e salva i dati dei giocatori con ProfileStore, che salva da solo all'uscita, ogni 5 minuti
-- e alla chiusura del server, registra gli errori e impedisce due sessioni insieme.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local ProfileStore = require(ServerScriptService.Vendor.ProfileStore)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

-- Cambiare questo nome fa ripartire tutti da zero.
local STORE_NAME = "PlayerData"
-- Più lungo dei circa 45 secondi con cui ProfileStore prende il posto di una sessione bloccata.
local LOAD_TIMEOUT_SECONDS = 90

type Profile = ProfileStore.Profile<Types.PlayerData>

-- any: ProfileStore accetta solo tabelle senza tipo.
local store: ProfileStore.ProfileStore<Types.PlayerData> =
	ProfileStore.New(STORE_NAME, PlayerData.new() :: any)
-- Solo i dati caricati davvero: chi non è qui non può correre né ricevere monete.
local profiles: { [Player]: Profile } = {}

local DataService = {}

local function sendData(player: Player, profile: Profile)
	Remotes.DataUpdate:FireClient(player, profile.Data)
	-- Gli attributi arrivano da soli a tutti, anche a chi entra dopo: li legge ArrivalBoards.
	player:SetAttribute("HasReachedEnd", PlayerData.hasReachedEnd(profile.Data))
end

local function onPlayerAdded(player: Player)
	local startedAt = os.clock()
	local profile = store:StartSessionAsync(
		`Player_{player.UserId}`,
		{
			Cancel = function(): boolean
				return player.Parent ~= Players or os.clock() - startedAt > LOAD_TIMEOUT_SECONDS
			end,
		} :: any -- Cancel manca nei tipi di ProfileStore
	)
	if not profile then
		-- Giocare con dati vuoti farebbe credere di aver perso tutto: meglio far rientrare.
		if player.Parent == Players then
			warn(`Dati di {player.UserId} non caricati: il giocatore deve rientrare`)
			player:Kick(Texts.DATA_NOT_LOADED)
		end
		return
	end
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profiles[player] = profile
	profile.OnSessionEnd:Connect(function()
		-- All'uscita il profilo è già stato tolto: qui si arriva se lo ha preso un altro server.
		if profiles[player] == profile then
			profiles[player] = nil
			player:Kick(Texts.DATA_SESSION_ENDED)
		end
	end)
	sendData(player, profile)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
end

-- Aspetta che i dati siano pronti. false se il giocatore esce prima o non si caricano.
function DataService.waitForData(player: Player): boolean
	while not profiles[player] and player.Parent == Players do
		task.wait()
	end
	return profiles[player] ~= nil
end

-- I dati aperti qui; nil se non si possono salvare. Si leggono soltanto: per cambiarli ci sono
-- addRace e changeData.
function DataService.getData(player: Player): Types.PlayerData?
	local profile = profiles[player]
	return if profile and profile:IsActive() then profile.Data else nil
end

-- Conta la corsa, dà le monete e aggiorna il record. false, senza cambiare nulla, se i dati non si possono salvare.
function DataService.addRace(
	player: Player,
	reward: Types.RaceReward,
	eventId: string,
	distance: number,
	isWin: boolean
): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		warn(`Corsa di {player.UserId} non registrata: i suoi dati non sono aperti qui`)
		return false
	end
	PlayerData.addRace(profile.Data, reward, eventId, distance, isWin)
	sendData(player, profile)
	return true
end

-- Applica change ai dati e li rimanda al giocatore. change non deve aspettare: finché non finisce,
-- nessun'altra richiesta può toccare gli stessi dati. nil, senza chiamarla, se non si possono salvare.
function DataService.changeData<Result>(player: Player, change: (data: Types.PlayerData) -> Result): Result?
	local data = DataService.getData(player)
	if not data then
		return nil
	end
	local result = change(data)
	sendData(player, profiles[player])
	return result
end

function DataService.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService

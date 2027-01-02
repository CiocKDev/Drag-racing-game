-- Controlla che ogni audio esista, abbia la licenza e che le musiche si diano il cambio senza accumularsi.

local fs = require("@lune/fs")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local MusicFade = require("../src/ReplicatedStorage/Shared/MusicFade")
local SoundConfig = require("../src/ReplicatedStorage/Shared/SoundConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local FRAME_SECONDS = 1 / 60
-- Forza degli audio originali, misurata in Studio con AudioAnalyzer: motore, musica (portati tutti alla
-- stessa forza da SoundConfig) e il momento più forte dei due click.
local ENGINE_LEVEL = 0.055
local MUSIC_LEVEL = 0.6
local HIT_LEVEL = 0.39
local MISS_LEVEL = 0.16
local LICENSES = { "Roblox", "APM Music", "Pro Sound Effects" }

local function advance(fade: any, seconds: number)
	for _ = 1, math.ceil(seconds / FRAME_SECONDS) do
		MusicFade.advance(fade, FRAME_SECONDS)
	end
end

local function assertNoSoundIds(folder: string)
	for _, name in fs.readDir(folder) do
		local path = `{folder}/{name}`
		if fs.isDir(path) then
			assertNoSoundIds(path)
		elseif name:match("%.luau$") and name ~= "SoundConfig.luau" then
			local source = fs.readFile(path)
			assert(not source:match("rbxassetid://%d"), `{path}: gli audio vanno in SoundConfig`)
		end
	end
end

return {
	["ogni audio ha titolo, licenza e volume"] = function()
		local seen = {}
		for _, group in
			{
				SoundConfig.ENGINES,
				SoundConfig.EFFECTS,
				SoundConfig.EVENTS,
				SoundConfig.ATTRACTIONS,
				SoundConfig.MUSIC,
			}
		do
			for name, asset in group do
				assert(asset.id > 0 and asset.title ~= "" and asset.volume > 0, name)
				assert(table.find(LICENSES, asset.license), `{name}: licenza sconosciuta`)
				assert(not seen[asset.id], `{name}: audio già usato`)
				seen[asset.id] = true
			end
		end
		assertNoSoundIds("src")
	end,

	["ogni auto ha un motore diverso, ogni zona e ogni evento il loro suono"] = function()
		local seen = {}
		for _, car in CarConfig.CAR_LIST do
			assert(SoundConfig.ENGINES[car.engineSound], car.id)
			assert(not seen[car.engineSound], `{car.id}: motore di un'altra auto`)
			seen[car.engineSound] = true
		end
		for _, zone in ZoneConfig.ZONES do
			assert(SoundConfig.MUSIC[zone.look.music], zone.id)
			assert(not seen[zone.look.music], `{zone.id}: musica di un'altra zona`)
			seen[zone.look.music] = true
		end
		local events = table.clone(LuckConfig.EVENTS)
		for _, event in LuckConfig.OWN_EVENTS do
			table.insert(events, event)
		end
		for _, event in events do
			if event.id ~= "NoEvent" then
				assert(event.sound and SoundConfig.EVENTS[event.sound], event.id)
				assert(not seen[event.sound], `{event.id}: suono di un altro evento`)
				seen[event.sound] = true
			end
		end
		assert(SoundConfig.ENGINES[SoundConfig.DEFAULT_ENGINE])
		assert(SoundConfig.MUSIC[SoundConfig.LOBBY_MUSIC])
	end,

	["il motore si sente sopra la musica e meno dei click"] = function()
		local music = MUSIC_LEVEL * SoundConfig.MUSIC_VOLUME
		local click = math.min(
			HIT_LEVEL * SoundConfig.EFFECTS.Hit.volume,
			MISS_LEVEL * SoundConfig.EFFECTS.Miss.volume
		)
		for _, volume in
			{
				FeedbackConfig.CRUISE_ENGINE_VOLUME,
				FeedbackConfig.FINAL_ENGINE_VOLUME,
				FeedbackConfig.CHARGED_ENGINE_VOLUME,
			}
		do
			assert(volume * ENGINE_LEVEL > music and volume * ENGINE_LEVEL < click)
		end
	end,

	["al portale le musiche si danno il cambio senza strappi"] = function()
		local fade = MusicFade.create()
		MusicFade.request(fade, "NeonCity")
		advance(fade, 3)
		assert(fade.decks[fade.active].name == "NeonCity" and fade.decks[fade.active].volume == 1)
		MusicFade.request(fade, "IceZone")
		advance(fade, SoundConfig.MUSIC_DELAY_SECONDS + SoundConfig.MUSIC_FADE_SECONDS / 2)
		-- A metà strada si sentono tutte e due.
		assert(math.abs(fade.decks[1].volume - 0.5) < 0.05)
		assert(math.abs(fade.decks[2].volume - 0.5) < 0.05)
		advance(fade, 2)
		assert(
			fade.decks[fade.active].name == "IceZone" and fade.decks[3 - fade.active].name == nil
		)
	end,

	["dopo centinaia di zone resta una sola musica, e il volume non salta mai"] = function()
		local fade = MusicFade.create()
		local biggestStep = FRAME_SECONDS / SoundConfig.MUSIC_FADE_SECONDS + 1e-9
		for index = 1, 500 do
			local zone = ZoneConfig.ZONES[index % #ZoneConfig.ZONES + 1]
			MusicFade.request(fade, zone.look.music)
			for _ = 1, index % 50 do
				local before = { fade.decks[1].volume, fade.decks[2].volume }
				local names = { fade.decks[1].name, fade.decks[2].name }
				MusicFade.advance(fade, FRAME_SECONDS)
				for deckIndex, deck in fade.decks do
					assert(math.abs(deck.volume - before[deckIndex]) <= biggestStep)
					-- Cambia musica solo un piatto che non si sente.
					assert(deck.name == names[deckIndex] or before[deckIndex] <= biggestStep)
				end
			end
		end
		MusicFade.request(fade, "Lobby")
		advance(fade, 5)
		assert(#fade.decks == 2)
		assert(fade.decks[fade.active].name == "Lobby" and fade.decks[fade.active].volume == 1)
		assert(fade.decks[3 - fade.active].volume == 0)
	end,

	["una zona attraversata di corsa non fa partire la sua musica"] = function()
		local fade = MusicFade.create()
		MusicFade.request(fade, "NeonCity")
		advance(fade, 3)
		for _, zone in ZoneConfig.ZONES do
			MusicFade.request(fade, zone.look.music)
			advance(fade, SoundConfig.MUSIC_DELAY_SECONDS / 2)
			assert(fade.decks[fade.active].name == "NeonCity")
		end
	end,

	["il silenzio è immediato con cut e dolce senza"] = function()
		local fade = MusicFade.create()
		MusicFade.request(fade, "NeonCity")
		advance(fade, 3)
		MusicFade.request(fade, nil)
		advance(fade, SoundConfig.MUSIC_DELAY_SECONDS + 0.2)
		assert(fade.decks[1].volume + fade.decks[2].volume > 0.5)
		MusicFade.cut(fade)
		assert(fade.decks[1].volume + fade.decks[2].volume == 0)
		advance(fade, 3)
		assert(fade.decks[1].name == nil and fade.decks[2].name == nil)
	end,
}

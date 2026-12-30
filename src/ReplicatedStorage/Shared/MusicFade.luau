--!strict
-- Il passaggio da una musica all'altra. Modulo puro: due piatti, come un DJ. Uno suona e l'altro sfuma,
-- quindi non ce ne sono mai più di due.

local SoundConfig = require("./SoundConfig")
local Types = require("./Types")

local MusicFade = {}

function MusicFade.create(): Types.MusicFade
	return {
		decks = { { volume = 0 }, { volume = 0 } } :: { Types.MusicDeck },
		active = 1,
		wantedSeconds = 0,
	}
end

-- La musica che si vuole sentire; nil per il silenzio.
function MusicFade.request(fade: Types.MusicFade, name: string?)
	if name ~= fade.wanted then
		fade.wanted = name
		fade.wantedSeconds = 0
	end
end

-- Toglie subito la musica, senza sfumare.
function MusicFade.cut(fade: Types.MusicFade)
	for _, deck in fade.decks do
		deck.name = nil
		deck.volume = 0
	end
	MusicFade.request(fade, nil)
end

-- Va chiamata a ogni fotogramma.
function MusicFade.advance(fade: Types.MusicFade, frameSeconds: number)
	fade.wantedSeconds += frameSeconds
	if
		fade.wanted ~= fade.decks[fade.active].name
		and fade.wantedSeconds >= SoundConfig.MUSIC_DELAY_SECONDS
	then
		local other = 3 - fade.active
		local deck = fade.decks[other]
		-- Se l'altro piatto sta ancora sfumando si aspetta: interromperlo farebbe uno strappo.
		if deck.volume == 0 or deck.name == fade.wanted then
			deck.name = fade.wanted
			fade.active = other
		end
	end
	local step = frameSeconds / SoundConfig.MUSIC_FADE_SECONDS
	for index, deck in fade.decks do
		if index == fade.active and deck.name then
			deck.volume = math.min(deck.volume + step, 1)
		else
			deck.volume = math.max(deck.volume - step, 0)
			if deck.volume == 0 then
				deck.name = nil
			end
		end
	end
end

return MusicFade

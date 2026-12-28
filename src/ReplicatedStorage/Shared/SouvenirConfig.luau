--!strict
-- I souvenir che si trovano a fine corsa, un gruppo per ogni zona. Per aggiungerne uno basta una voce
-- qui e il suo nome in Texts.SOUVENIR_NAMES. Modulo puro: i numeri casuali arrivano come parametri.

local Types = require("./Types")
local ZoneConfig = require("./ZoneConfig")

-- La chiave è l'id in ZoneConfig. Le icone sono provvisorie, finché non ci sono i modelli.
local SOUVENIRS: { [string]: { Types.SouvenirData } } = {
	NeonCity = {
		{ id = "ToyTaxi", icon = "🚕" },
		{ id = "GlowHeadphones", icon = "🎧" },
		{ id = "MiniTrafficLight", icon = "🚦" },
		{ id = "RubberHotDog", icon = "🌭" },
	},
	TropicalBeach = {
		{ id = "SingingShell", icon = "🐚" },
		{ id = "CoconutCup", icon = "🥥" },
		{ id = "RubberCrab", icon = "🦀" },
		{ id = "PocketPalm", icon = "🌴" },
	},
	DesertCanyon = {
		{ id = "MiniCactus", icon = "🌵" },
		{ id = "GlassScorpion", icon = "🦂" },
		{ id = "WindupCamel", icon = "🐪" },
		{ id = "AncientVase", icon = "🏺" },
	},
	IceZone = {
		{ id = "RubberPenguin", icon = "🐧" },
		{ id = "PocketSnowman", icon = "⛄" },
		{ id = "FingerSkis", icon = "🎿" },
		{ id = "WarmGlove", icon = "🧤" },
	},
	LavaZone = {
		{ id = "MiniVolcano", icon = "🌋" },
		{ id = "BottledFlame", icon = "🔥" },
		{ id = "LavaDragon", icon = "🐉" },
		{ id = "HotEgg", icon = "🥚" },
	},
	CandyWorld = {
		{ id = "GiantLollipop", icon = "🍭" },
		{ id = "BouncyDonut", icon = "🍩" },
		{ id = "MusicCupcake", icon = "🧁" },
		{ id = "EndlessCandy", icon = "🍬" },
	},
	DinosaurJungle = {
		{ id = "PlushRex", icon = "🦖" },
		{ id = "InflatableLongneck", icon = "🦕" },
		{ id = "AncientBone", icon = "🦴" },
		{ id = "GiantFern", icon = "🌿" },
	},
	UnderwaterAbyss = {
		{ id = "PlushOctopus", icon = "🐙" },
		{ id = "RoundPuffer", icon = "🐡" },
		{ id = "SunkenAnchor", icon = "⚓" },
		{ id = "AbyssTrident", icon = "🔱" },
	},
	CyberCity = {
		{ id = "PocketRobot", icon = "🤖" },
		{ id = "PixelMonster", icon = "👾" },
		{ id = "LostDisk", icon = "💾" },
		{ id = "EndlessBattery", icon = "🔋" },
	},
	OuterSpace = {
		{ id = "ToyRocket", icon = "🚀" },
		{ id = "RubberAlien", icon = "👽" },
		{ id = "MoonPiece", icon = "🌙" },
		{ id = "MiniSaucer", icon = "🛸" },
	},
	RainbowVoid = {
		{ id = "BottledRainbow", icon = "🌈" },
		{ id = "TinyUnicorn", icon = "🦄" },
		{ id = "VoidCrown", icon = "👑" },
		{ id = "LastStar", icon = "🌟" },
	},
}

-- Dalla più rara alla più comune. Le probabilità, da 0 a 1, valgono con tutti i cambi sbagliati e con
-- tutti azzeccati; in mezzo crescono in proporzione. Ciò che resta è Normal.
local RARE_VERSIONS: { Types.SouvenirVersionData } = {
	{ id = "Rainbow", minChance = 0.003, maxChance = 0.04 }, -- provvisorio
	{ id = "Gold", minChance = 0.03, maxChance = 0.2 }, -- provvisorio
}

local SouvenirConfig = {
	SOUVENIRS = SOUVENIRS,
	RARE_VERSIONS = RARE_VERSIONS,
	-- Monete di un doppione, in parti del potenziale dell'auto: circa un ottavo di una buona corsa in Solo.
	DUPLICATE_POTENTIAL_SHARE = 0.02, -- provvisorio
}

-- Il souvenir di chi si ferma a distance metri: tutti quelli della zona sono ugualmente probabili.
-- randomValue è tra 0 compreso e 1 escluso, come nelle altre funzioni.
function SouvenirConfig.pickSouvenir(distance: number, randomValue: number): Types.SouvenirData
	local souvenirs = SOUVENIRS[ZoneConfig.getZoneAt(distance).id]
	return souvenirs[math.floor(randomValue * #souvenirs) + 1]
end

function SouvenirConfig.getIcon(souvenirId: string): string
	for _, souvenirs in SOUVENIRS do
		for _, souvenir in souvenirs do
			if souvenir.id == souvenirId then
				return souvenir.icon
			end
		end
	end
	return ""
end

-- hitShare è la quota di cambi azzeccati, da 0 a 1.
function SouvenirConfig.pickVersion(hitShare: number, randomValue: number): Types.SouvenirVersion
	local reachedChance = 0
	for _, version in RARE_VERSIONS do
		reachedChance += version.minChance + (version.maxChance - version.minChance) * hitShare
		if randomValue < reachedChance then
			return version.id
		end
	end
	return "Normal"
end

-- Dipende dall'auto e non dalla zona: un colpo di fortuna non deve pagare di più.
function SouvenirConfig.getDuplicateCoins(car: Types.CarData): number
	return math.max(math.round(car.potential * SouvenirConfig.DUPLICATE_POTENTIAL_SHARE), 1)
end

-- La versione più rara tra quelle trovate; nil se non ce n'è nessuna.
function SouvenirConfig.getBestVersion(foundVersions: { string }): Types.SouvenirVersion?
	for _, version in RARE_VERSIONS do
		if table.find(foundVersions, version.id) then
			return version.id
		end
	end
	return if #foundVersions > 0 then "Normal" else nil
end

return SouvenirConfig

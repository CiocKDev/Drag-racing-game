-- Controlla i souvenir: un gruppo per zona, probabilità delle versioni, doppioni e testi.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local SouvenirConfig = require("../src/ReplicatedStorage/Shared/SouvenirConfig")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local SAMPLE_COUNT = 10000

-- Quota di ogni versione su tutti i numeri casuali possibili, presi a distanza uguale.
local function getVersionShares(hitShare)
	local shares = { Normal = 0, Gold = 0, Rainbow = 0 }
	for index = 0, SAMPLE_COUNT - 1 do
		shares[SouvenirConfig.pickVersion(hitShare, index / SAMPLE_COUNT)] += 1 / SAMPLE_COUNT
	end
	return shares
end

return {
	["ogni zona ha i suoi souvenir, con id unico, icona e nome"] = function()
		local seenIds = {}
		local groupCount = 0
		for _ in SouvenirConfig.SOUVENIRS do
			groupCount += 1
		end
		assert(groupCount == #ZoneConfig.ZONES, "Un gruppo non corrisponde a nessuna zona")
		for _, zone in ZoneConfig.ZONES do
			local souvenirs = SouvenirConfig.SOUVENIRS[zone.id]
			assert(souvenirs and #souvenirs > 0, `{zone.id} non ha souvenir`)
			for _, souvenir in souvenirs do
				assert(not seenIds[souvenir.id], `{souvenir.id} è doppio`)
				seenIds[souvenir.id] = true
				assert(Texts.SOUVENIR_NAMES[souvenir.id], `{souvenir.id} non ha un nome`)
				assert(SouvenirConfig.getIcon(souvenir.id) == souvenir.icon and souvenir.icon ~= "")
			end
		end
	end,

	["ogni modello in Assets/Souvenirs è di un souvenir esistente e sta nella casella"] = function()
		local folder = "src/ReplicatedStorage/Assets/Souvenirs"
		for _, fileName in fs.readDir(folder) do
			local id = string.match(fileName, "^(%w+)%.rbxm$")
			if id then
				assert(SouvenirConfig.getIcon(id) ~= "", `{id} non esiste`)
				local model = roblox.deserializeModel(fs.readFile(`{folder}/{fileName}`))[1]
				assert(model.Name == id and model.PrimaryPart, id)
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						assert(part.Anchored and not part.CanCollide, id)
						local reach = part.CFrame.Position.Magnitude
						assert(reach < 2.5 and part.Size.Magnitude < 6, `{id}: {part.Name}`)
					end
				end
			end
		end
		for _, zoneId in { "NeonCity", "TropicalBeach", "RainbowVoid" } do
			for _, souvenir in SouvenirConfig.SOUVENIRS[zoneId] do
				assert(fs.isFile(`{folder}/{souvenir.id}.rbxm`), `manca {souvenir.id}`)
			end
		end
	end,

	["il souvenir è della zona raggiunta e possono uscire tutti, ugualmente spesso"] = function()
		local zoneStart = 0
		for _, zone in ZoneConfig.ZONES do
			local souvenirs = SouvenirConfig.SOUVENIRS[zone.id]
			for _, distance in { zoneStart, zoneStart + zone.length - 0.01 } do
				for index, souvenir in souvenirs do
					local first = SouvenirConfig.pickSouvenir(distance, (index - 1) / #souvenirs)
					local last = SouvenirConfig.pickSouvenir(distance, index / #souvenirs - 1e-9)
					assert(first == souvenir and last == souvenir, `{zone.id}, {distance} m`)
				end
			end
			zoneStart += zone.length
		end
		local lastZone = ZoneConfig.ZONES[#ZoneConfig.ZONES]
		local beyond = SouvenirConfig.pickSouvenir(ZoneConfig.ROAD_LENGTH + 100, 0)
		assert(beyond == SouvenirConfig.SOUVENIRS[lastZone.id][1], "Oltre la fine della strada")
	end,

	["le versioni escono con le probabilità scritte nella configurazione"] = function()
		for hitShare, key in { [0] = "minChance", [1] = "maxChance" } do
			local shares = getVersionShares(hitShare)
			for _, version in SouvenirConfig.RARE_VERSIONS do
				local difference = math.abs(shares[version.id] - version[key])
				assert(difference < 2 / SAMPLE_COUNT, `{version.id}: {shares[version.id]}`)
			end
		end
	end,

	["ogni cambio azzeccato in più rende più facili Oro e Arcobaleno"] = function()
		local previous = getVersionShares(0)
		for hits = 1, 5 do
			local shares = getVersionShares(hits / 5)
			assert(shares.Gold > previous.Gold and shares.Rainbow > previous.Rainbow)
			assert(shares.Normal > shares.Gold and shares.Gold > shares.Rainbow)
			previous = shares
		end
	end,

	["un souvenir nuovo va nell'Album, un doppione dà monete; un'altra versione è nuova"] = function()
		local data = PlayerData.new()
		local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
		assert(PlayerData.addSouvenir(data, "ToyTaxi", "Normal", car).duplicateCoins == 0)
		assert(data.coins == 0)
		local duplicate = PlayerData.addSouvenir(data, "ToyTaxi", "Normal", car)
		assert(duplicate.duplicateCoins == SouvenirConfig.getDuplicateCoins(car))
		assert(data.coins == duplicate.duplicateCoins, "Monete del doppione non date")
		assert(PlayerData.addSouvenir(data, "ToyTaxi", "Gold", car).duplicateCoins == 0)
		assert(#data.souvenirs.ToyTaxi == 2, "Versioni sbagliate nell'Album")
	end,

	["ogni zona ha una vernice, con id unico, nome e colori validi"] = function()
		local seenIds = {}
		assert(#SouvenirConfig.PAINTS == #ZoneConfig.ZONES, "Le vernici non sono una per zona")
		for _, zone in ZoneConfig.ZONES do
			local paint = SouvenirConfig.getZonePaint(zone.id)
			assert(paint, `{zone.id} non ha una vernice`)
			assert(not seenIds[paint.id], `{paint.id} è doppia`)
			seenIds[paint.id] = true
			assert(Texts.PAINT_NAMES[paint.id], `{paint.id} non ha un nome`)
			assert(SouvenirConfig.getPaint(paint.id) == paint)
			for _, hex in { paint.bodyHex, paint.accentHex } do
				assert(string.match(hex, "^#%x%x%x%x%x%x$"), `{paint.id}: {hex}`)
			end
		end
	end,

	["completare una pagina sblocca la sua vernice, una volta sola"] = function()
		local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
		for _, zone in ZoneConfig.ZONES do
			local data = PlayerData.new()
			local souvenirs = SouvenirConfig.SOUVENIRS[zone.id]
			for index, souvenir in souvenirs do
				-- Due versioni dello stesso souvenir non valgono per due.
				local gold = PlayerData.addSouvenir(data, souvenir.id, "Gold", car)
				local normal = PlayerData.addSouvenir(data, souvenir.id, "Normal", car)
				local paint = SouvenirConfig.getZonePaint(zone.id)
				local expected = if index == #souvenirs then paint.id else nil
				assert(gold.unlockedPaintId == expected, `{zone.id}, souvenir {index}`)
				assert(normal.unlockedPaintId == nil, "Vernice annunciata due volte")
				assert(#data.paints == (if expected then 1 else 0))
			end
			assert(data.selectedPaint == "", "La vernice non va messa da sola")
		end
	end,

	["i doppioni valgono poco e crescono con l'auto"] = function()
		local previousCoins = 0
		for _, car in CarConfig.CAR_LIST do
			local coins = SouvenirConfig.getDuplicateCoins(car)
			assert(coins > previousCoins, `{car.id}: {coins} monete`)
			local soloCoins = car.potential * RewardConfig.SOLO_FACTOR
			assert(coins < soloCoins * 0.25, `{car.id}: un doppione vale quasi una corsa`)
			previousCoins = coins
		end
	end,

	["l'Album mostra la versione più rara e le elenca in ordine"] = function()
		assert(SouvenirConfig.getBestVersion({}) == nil)
		assert(SouvenirConfig.getBestVersion({ "Normal" }) == "Normal")
		assert(SouvenirConfig.getBestVersion({ "Normal", "Rainbow", "Gold" }) == "Rainbow")
		assert(Texts.formatSouvenirVersions({ "Gold", "Normal" }) == "Normale  Oro")
		assert(Texts.formatSouvenirVersions({}) == "")
	end,
}

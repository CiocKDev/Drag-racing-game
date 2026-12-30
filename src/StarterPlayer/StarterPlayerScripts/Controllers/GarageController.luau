--!strict
-- Il garage della lobby: ogni auto sta su una pedana. Ci si avvicina e si clicca per sceglierla, e di
-- nuovo per potenziarla o verniciarla; quelle da comprare sono sagome scure con il prezzo. Ognuno vede
-- le sue. Prezzo e possesso li controlla il server (ShopService, AlbumService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)
local UpgradeController = require(script.Parent.UpgradeController)

local Remotes = ReplicatedStorage.Remotes

local LOCKED_COLOR = Color3.fromRGB(38, 38, 50)
local IN_USE_COLOR = Color3.fromRGB(40, 230, 80)
-- L'aspetto di un'auto da comprare, al posto della vernice.
local LOCKED_LOOK = "Locked"
local COLORS = UIElements.COLORS
-- Un colore per fascia, da CarData.tier.
local TIER_COLORS: { Color3 } = {
	Color3.fromRGB(80, 90, 120),
	Color3.fromRGB(40, 110, 170),
	Color3.fromRGB(130, 60, 170),
	Color3.fromRGB(190, 120, 20),
}

-- Due file, una di fronte all'altra: distanza di ognuna dal centro del garage.
local ROW_OFFSET = 34
local STAND_SIZE = Vector3.new(12, 0.6, 22)
local HITBOX_SIZE = Vector3.new(8, 7, 19)
local LABEL_SIZE = UDim2.fromScale(14, 7.5)
local LABEL_HEIGHT = 11
local LABEL_VISIBLE_STUDS = 150
local PROMPT_STUDS = 13
local CLICK_STUDS = 30
-- Comprare chiede di tenere premuto: non si spendono monete per sbaglio.
local BUY_HOLD_SECONDS = 0.6

type Stand = {
	car: Types.CarData,
	platform: Part,
	stateLabel: TextLabel,
	statsLabel: TextLabel,
	potentialLabel: TextLabel,
	prompt: ProximityPrompt,
	clickDetector: ClickDetector,
	model: Model?,
	-- Vernice, o LOCKED_LOOK, e dettagli con cui è disegnata l'auto; nil finché non lo è.
	shownLook: string?,
	shownDetails: { string },
}

local stands: { Stand } = {}
local playerData: Types.PlayerData? = nil
-- true mentre si aspetta la risposta del server.
local isWaiting = false

local GarageController = {}

local function createPart(parent: Instance, name: string, size: Vector3, position: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = position
	part.Parent = parent
	return part
end

-- Manda una richiesta al server, se le monete bastano, e ne scrive l'esito.
local function sendRequest(
	remote: RemoteFunction,
	price: number,
	doneText: string,
	itemId: string,
	statId: string?
)
	local data = playerData
	if isWaiting or not data then
		return
	end
	if data.coins < price then
		UIController.showLobbyMessage(Texts.formatMissingCoins(price - data.coins))
		return
	end
	isWaiting = true
	-- Se il server non risponde il garage deve restare utilizzabile.
	local hasAnswer, answer = pcall(remote.InvokeServer, remote, itemId, statId)
	isWaiting = false
	if not hasAnswer then
		warn(`{remote.Name} per {itemId} non riuscita: {answer}`)
		answer = "Unavailable"
	end
	UIController.showLobbyMessage(
		if answer == "Done"
			then doneText
			else Texts.SHOP_MESSAGES[answer] or Texts.SHOP_MESSAGES.Unavailable
	)
end

local function requestUpgrade(car: Types.CarData, statId: string)
	local data = playerData
	if not data then
		return
	end
	local level = UpgradeConfig.getLevel(PlayerData.getUpgrades(data, car.id), statId)
	if level < UpgradeConfig.MAX_LEVEL then
		local price = UpgradeConfig.getPrice(car, level + 1)
		sendRequest(Remotes.BuyUpgrade, price, Texts.formatUpgradeDone(statId), car.id, statId)
	end
end

local function requestPaint(paintId: string)
	local data = playerData
	if not data or paintId == PlayerData.getSelectedPaint(data) then
		return
	end
	local paint = SouvenirConfig.getPaint(paintId)
	if paint and not PlayerData.ownsPaint(data, paintId) then
		UIController.showLobbyMessage(
			Texts.formatPaintLocked(paint.zoneId, PlayerData.isZoneHidden(data, paint.zoneId))
		)
		return
	end
	sendRequest(Remotes.SelectPaint, 0, Texts.formatPaintChosen(paintId), paintId)
end

-- Compra l'auto, la sceglie se è già del giocatore, o la potenzia se è quella in uso.
local function useStand(car: Types.CarData, platform: Part)
	local data = playerData
	if not data then
		return
	end
	if not PlayerData.ownsCar(data, car.id) then
		sendRequest(Remotes.BuyCar, car.price, Texts.formatCarChosen(car.id), car.id)
	elseif PlayerData.getSelectedCar(data) ~= car then
		sendRequest(Remotes.SelectCar, 0, Texts.formatCarChosen(car.id), car.id)
	else
		UpgradeController.open(car, data, platform.Position, function(statId: string)
			requestUpgrade(car, statId)
		end, requestPaint)
	end
end

local function drawCar(stand: Stand, look: string, upgrades: Types.CarUpgrades)
	local details = UpgradeConfig.getDetailNames(upgrades)
	local isFirstDraw = stand.shownLook == nil
	if stand.shownLook == look and #stand.shownDetails == #details then
		return
	end
	local oldDetails = stand.shownDetails
	stand.shownLook = look
	stand.shownDetails = details
	if stand.model then
		stand.model:Destroy()
	end
	local model = CarRenderer.build(stand.car, look, upgrades)
	if look == LOCKED_LOOK then
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Color = LOCKED_COLOR
			end
		end
	end
	model:PivotTo(stand.platform.CFrame + Vector3.new(0, STAND_SIZE.Y / 2, 0))
	model.Parent = stand.platform
	stand.model = model
	-- Un dettaglio appena comprato si fa notare; quelli già presenti all'ingresso no.
	if not isFirstDraw then
		for _, detail in details do
			if not table.find(oldDetails, detail) then
				CarRenderer.playUpgrade(model, detail)
			end
		end
	end
end

local function refresh(data: Types.PlayerData)
	local selectedCar = PlayerData.getSelectedCar(data)
	for _, stand in stands do
		local car = stand.car
		local isOwned = PlayerData.ownsCar(data, car.id)
		local isSelected = car == selectedCar
		-- La vernice sta sull'auto in uso: le altre restano riconoscibili dal loro colore.
		drawCar(
			stand,
			if not isOwned
				then LOCKED_LOOK
				elseif isSelected then PlayerData.getSelectedPaint(data)
				else "",
			PlayerData.getUpgrades(data, car.id)
		)
		stand.platform.Color = if isSelected then IN_USE_COLOR else TIER_COLORS[car.tier]
		stand.platform.Material = if isSelected
			then Enum.Material.Neon
			else Enum.Material.SmoothPlastic
		stand.stateLabel.Text = if isSelected
			then Texts.CAR_IN_USE
			elseif isOwned then Texts.CAR_OWNED
			else Texts.formatCoins(car.price)
		local upgradedCar = UpgradeConfig.getUpgradedCar(car, PlayerData.getUpgrades(data, car.id))
		stand.statsLabel.Text = Texts.formatStats(upgradedCar)
		stand.potentialLabel.Text = Texts.formatPotential(upgradedCar.potential)
		stand.prompt.Enabled = true
		stand.prompt.ActionText = if isSelected
			then Texts.UPGRADE
			elseif isOwned then Texts.SELECT
			else Texts.BUY
		stand.prompt.HoldDuration = if isOwned then 0 else BUY_HOLD_SECONDS
		-- Il click diretto sull'auto non compra: a 0 il cursore non cambia.
		stand.clickDetector.MaxActivationDistance = if isOwned then CLICK_STUDS else 0
	end
end

-- Gli eventi che non hanno tutte le auto.
local function getSpecialEventIds(car: Types.CarData): { string }
	local eventIds = {}
	for _, event in LuckConfig.getEvents(car) do
		if event.minCarTier > 1 and event.minCarTier <= car.tier then
			table.insert(eventIds, event.id)
		end
	end
	return eventIds
end

local function createStand(parent: Instance, car: Types.CarData, position: CFrame): Stand
	local platform = createPart(parent, car.id, STAND_SIZE, position)
	-- Le auto non hanno collisioni: questa scatola invisibile si può cliccare e non si attraversa.
	local hitbox = createPart(
		platform,
		"Hitbox",
		HITBOX_SIZE,
		position + Vector3.new(0, (STAND_SIZE.Y + HITBOX_SIZE.Y) / 2, 0)
	)
	hitbox.Transparency = 1

	local clickDetector = Instance.new("ClickDetector")
	clickDetector.Parent = hitbox
	clickDetector.MouseClick:Connect(function()
		useStand(car, platform)
	end)

	-- Davanti al muso, dove arriva chi si avvicina.
	local front = Instance.new("Attachment")
	front.Position = Vector3.new(0, 0, -HITBOX_SIZE.Z / 2)
	front.Parent = hitbox
	local prompt = Instance.new("ProximityPrompt")
	-- Lo disegna PromptView.
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Enabled = false
	prompt.ObjectText = Texts.getCarName(car.id)
	prompt.MaxActivationDistance = PROMPT_STUDS
	prompt.RequiresLineOfSight = false
	prompt.Parent = front
	prompt.Triggered:Connect(function()
		useStand(car, platform)
	end)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = LABEL_SIZE
	billboard.StudsOffsetWorldSpace = Vector3.new(0, LABEL_HEIGHT, 0)
	billboard.MaxDistance = LABEL_VISIBLE_STUDS
	billboard.LightInfluence = 0
	billboard.Parent = platform
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(0.95, 0.92)
	card.BackgroundColor3 = COLORS.Base
	card.BorderSizePixel = 0
	card.Parent = billboard
	UIElements.addCorner(card, 0.12)
	UIElements.addBorder(card, COLORS.Garage)
	local function createLine(name: string, top: number, height: number): TextLabel
		return UIElements.createLabel(
			card,
			name,
			UDim2.fromScale(0.5, top),
			UDim2.fromScale(0.94, height)
		)
	end
	createLine("CarName", 0.04, 0.28).Text = Texts.getCarName(car.id)
	local stateLabel = createLine("State", 0.32, 0.22)
	stateLabel.TextColor3 = COLORS.Coins
	local statsLabel = createLine("Stats", 0.55, 0.13)
	local potentialLabel = createLine("Potential", 0.69, 0.13)
	createLine("Events", 0.83, 0.13).Text = Texts.formatSpecialEvents(getSpecialEventIds(car))
	return {
		car = car,
		platform = platform,
		stateLabel = stateLabel,
		statsLabel = statsLabel,
		potentialLabel = potentialLabel,
		prompt = prompt,
		clickDetector = clickDetector,
		model = nil,
		shownLook = nil,
		shownDetails = {},
	}
end

function GarageController.start()
	local floor =
		workspace:WaitForChild("Lobby"):WaitForChild("Garage"):WaitForChild("Floor") :: BasePart
	local folder = Instance.new("Folder")
	folder.Name = "GarageCars"
	-- Le pedane si dividono la lunghezza del pavimento: un'auto in più trova posto da sola.
	local carsPerRow = math.ceil(#CarConfig.CAR_LIST / 2)
	local spacing = floor.Size.X / carsPerRow
	for index, car in CarConfig.CAR_LIST do
		local column = (index - 1) // 2
		local side = if index % 2 == 1 then -1 else 1
		local x = (column + 0.5) * spacing - floor.Size.X / 2
		local y = (floor.Size.Y + STAND_SIZE.Y) / 2
		-- Il davanti di un'auto è verso -Z: la fila a Z negativo si gira verso il centro.
		local turn = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
		local position = floor.CFrame * CFrame.new(x, y, side * ROW_OFFSET) * turn
		table.insert(stands, createStand(folder, car, position))
	end
	folder.Parent = workspace
	UIController.addDataHandler(function(data: Types.PlayerData)
		playerData = data
		refresh(data)
		UpgradeController.refresh(data)
	end)
end

return GarageController

--!strict
-- Interfaccia della corsa: semaforo, rarità, distanza e tempo rimasto; barra della carica e contagiri
-- stanno in RaceGauges, le barre della zona in ZoneBars.
-- A fine corsa, schermata del risultato con RIGIOCA e VAI ALLA LOBBY; contro altri, anche la classifica.
-- In lobby, i pulsanti che aprono i pannelli a scomparsa, la striscia di chi è in coda e i messaggi brevi.
-- In alto a sinistra, sempre, le monete.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceGauges = require(script.Parent.RaceGauges)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local RewardConfig = require(ReplicatedStorage.Shared.RewardConfig)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local SouvenirTile = require(script.Parent.SouvenirTile)
local UIElements = require(script.Parent.UIElements)
local ZoneBars = require(script.Parent.ZoneBars)
local ZoneTransition = require(ReplicatedStorage.Shared.ZoneTransition)

local Remotes = ReplicatedStorage.Remotes
local createLabel = UIElements.createLabel
local COLORS = UIElements.COLORS

local LIGHT_OFF_COLOR = Color3.fromRGB(58, 60, 104)
local YELLOW_COLOR = Color3.fromRGB(255, 200, 0)
local GREEN_COLOR = COLORS.Go
local TEXT_COLOR = COLORS.Text
local FAILED_COLOR = COLORS.Danger
local COINS_COLOR = COLORS.Coins
local RECORD_COLOR = COLORS.Coins

-- Dove sta la scritta al centro, in parti di schermo dall'alto.
local MESSAGE_TOP = 0.365

-- Altezza di una riga della classifica, in parti del suo riquadro.
local STANDING_HEIGHT = 0.17
-- Quanto si ingrandiscono i metri allo scadere, e in quanto tempo.
local FINISH_DISTANCE_SCALE = 1.7 -- provvisorio
local FINISH_GROW_SECONDS = 0.35 -- provvisorio

local LOBBY_MESSAGE_SECONDS = 3
-- I pulsanti della lobby, quadrati, in colonna a sinistra sotto le monete.
local MENU_LEFT = 0.012
local MENU_TOP = 0.13
local MENU_SIZE = 0.14
local MENU_SPACING = 0.16

-- Contiene tutto ciò che si vede durante la corsa.
local raceView: Frame
local distanceLabel: TextLabel
local timeLabel: TextLabel
local rarityLabel: TextLabel
local messageLabel: TextLabel
local recordLabel: TextLabel
-- Attraversando un portale: nome della zona e lampo su tutto lo schermo.
local zoneNameLabel: TextLabel
local zoneFlash: Frame
local trafficLight: Frame
local yellowLights: { Frame } = {}
local greenLight: Frame
local resultView: Frame
local resultTitleLabel: TextLabel
local resultDistanceLabel: TextLabel
local resultRarityLabel: TextLabel
local resultCoinsFrame: Frame
local resultCoinsLabel: TextLabel
local resultDetailLabel: TextLabel
local resultSouvenirFrame: Frame
local resultSouvenirTile: SouvenirTile.Tile
local resultSouvenirLabel: TextLabel
local resultSouvenirDetailLabel: TextLabel
-- Compare solo quando la corsa ha sbloccato una vernice.
local resultPaintFrame: Frame
local resultPaintLabel: TextLabel
local resultGoalLabel: TextLabel
-- Classifica della gara contro altri; nascosta in Solo.
local standingsFrame: Frame
-- La scelta di chi non è partito: continuare a guardare o tornare in lobby.
local watchChoiceFrame: Frame
local keepWatchingButton: TextButton
local queueFrame: Frame
local queueLabel: TextLabel
local leaveQueueHandler: (() -> ())? = nil
local lobbyView: Frame
local lobbyMessageFrame: Frame
local lobbyMessageLabel: TextLabel
-- Quanti messaggi sono stati mostrati in lobby: distingue l'ultimo dai precedenti.
local lobbyMessageCount = 0
local coinsLabel: TextLabel
-- Monete scritte in alto; nil finché non arrivano i dati.
local shownCoins: number? = nil
-- Attiva solo mentre le monete contano.
local coinsConnection: RBXScriptConnection? = nil
local replayButton: TextButton
local replayHandler: (() -> ())? = nil
local lobbyHandler: (() -> ())? = nil
-- Da fine corsa: va in lobby e apre la scelta degli amici.
local inviteHandler: (() -> ())? = nil
-- Gli ultimi dati arrivati dal server; nil finché non arrivano.
local playerData: Types.PlayerData? = nil
local dataHandlers: { (data: Types.PlayerData) -> () } = {}
export type MenuName = "Album" | "Map" | "Friends" | "Settings"
type MenuButton = {
	button: TextButton,
	label: TextLabel,
	-- Il pallino che chiede attenzione.
	badge: Frame,
	color: Color3,
	onPressed: (() -> ())?,
}
local menuButtons: { [MenuName]: MenuButton } = {}
-- Le schermate della lobby che occupano lo stesso posto.
local exclusivePanels: { Frame } = {}

local messageScale: UIScale
local rarityScale: UIScale
local recordScale: UIScale
local zoneNameScale: UIScale
local distanceScale: UIScale
-- I nomi di chi si supera: più di uno, perché si possono superare due avversari di fila.
type OvertakeLabel = { label: TextLabel, scale: UIScale, side: number, seconds: number }
local overtakeLabels: { OvertakeLabel } = {}
local lastOvertakeLabel = 0
-- Le luci del semaforo si gonfiano quando si accendono: secondi da allora, nell'ordine delle luci.
local lightScales: { UIScale } = {}
local lightSeconds: { number } = {}
local shownLightCount = 0
-- La rarità sta contando da countFrom a countTo; nil finché non ce n'è una.
local countFrom: number? = nil
local countTo = 0
-- Secondi dall'ultima rarità: servono a contare e a rimbalzare.
local raritySeconds = math.huge
local recordSeconds = math.huge
local zoneNameSeconds = math.huge
local finishSeconds = math.huge
local zoneFlashSeconds = math.huge
-- true se il lampo deve coprire tutto, per nascondere un cambio di inquadratura.
local isFlashFull = false
-- true se al centro c'è la rarità, e non un messaggio.
local isRarityCentered = false

local UIController = {}

function UIController.getRarityColor(rarity: number): Color3
	local color = TEXT_COLOR
	for _, tier in RaceConfig.RARITY_TIERS do
		if rarity >= tier.minRarity then
			color = Color3.fromHex(tier.colorHex)
		end
	end
	return color
end

local createScale = UIElements.addScale

local function createLight(parent: Instance, order: number): Frame
	-- Il posto resta fermo: se si gonfiasse lui, sposterebbe le altre luci.
	local slot = Instance.new("Frame")
	slot.Name = `Light{order}`
	slot.LayoutOrder = order
	slot.Size = UDim2.fromScale(0.7, 0.7)
	slot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	slot.BackgroundTransparency = 1
	slot.Parent = parent

	local light = Instance.new("Frame")
	light.Name = "Bulb"
	light.AnchorPoint = Vector2.new(0.5, 0.5)
	light.Position = UDim2.fromScale(0.5, 0.5)
	light.Size = UDim2.fromScale(1, 1)
	light.BackgroundColor3 = LIGHT_OFF_COLOR
	light.Parent = slot
	UIElements.addBorder(light, COLORS.Line)
	lightScales[order] = createScale(light)
	lightSeconds[order] = math.huge

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = light
	return light
end

local function createTrafficLight(parent: Instance)
	local lightCount = RaceConfig.YELLOW_LIGHT_COUNT + 1

	trafficLight = UIElements.createPanel(
		parent,
		"TrafficLight",
		Vector2.new(0.5, 0),
		UDim2.fromScale(0.5, 0.235),
		UDim2.fromScale(0.1 * lightCount, 0.105),
		COLORS.Line
	)
	trafficLight.SizeConstraint = Enum.SizeConstraint.RelativeYY

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.04, 0)
	layout.Parent = trafficLight

	for index = 1, RaceConfig.YELLOW_LIGHT_COUNT do
		table.insert(yellowLights, createLight(trafficLight, index))
	end
	greenLight = createLight(trafficLight, lightCount)
end

local function createView(parent: Instance, name: string): Frame
	local view = Instance.new("Frame")
	view.Name = name
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Visible = false
	view.Parent = parent
	return view
end

local function onReplayActivated()
	-- Nasconderla subito evita di chiedere due corse con un doppio click.
	resultView.Visible = false
	GuiService.SelectedObject = nil
	if replayHandler then
		replayHandler()
	end
end

local function onLobbyActivated()
	resultView.Visible = false
	watchChoiceFrame.Visible = false
	GuiService.SelectedObject = nil
	if lobbyHandler then
		lobbyHandler()
	end
end

local function onInviteActivated()
	resultView.Visible = false
	GuiService.SelectedObject = nil
	if inviteHandler then
		inviteHandler()
	end
end

-- Con il controller un pulsante si preme solo se è selezionato.
local function selectForGamepad(button: TextButton)
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then
		GuiService.SelectedObject = button
	end
end

local function createWatchChoice(parent: Instance)
	watchChoiceFrame = createView(parent, "WatchChoice")
	keepWatchingButton = UIElements.createButton(
		watchChoiceFrame,
		"KeepWatching",
		UDim2.fromScale(0.66, 0.72),
		UDim2.fromScale(0.28, 0.12),
		COLORS.Go,
		Texts.KEEP_WATCHING,
		"Fill",
		"Body"
	)
	keepWatchingButton.Activated:Connect(function()
		watchChoiceFrame.Visible = false
		GuiService.SelectedObject = nil
	end)
	UIElements.createButton(
		watchChoiceFrame,
		"Lobby",
		UDim2.fromScale(0.34, 0.72),
		UDim2.fromScale(0.28, 0.12),
		COLORS.Queue,
		Texts.TO_LOBBY,
		"Outline",
		"Body"
	).Activated
		:Connect(onLobbyActivated)
end

local function createStandings(parent: Instance)
	-- A sinistra, sotto le monete guadagnate.
	standingsFrame = UIElements.createPanel(
		parent,
		"Standings",
		Vector2.zero,
		UDim2.fromScale(0.015, 0.37),
		UDim2.fromScale(0.2, 0.32),
		COLORS.Queue
	)
	standingsFrame.Visible = false
	local margin = Instance.new("UIPadding")
	margin.PaddingLeft = UDim.new(0.06, 0)
	margin.PaddingRight = UDim.new(0.06, 0)
	margin.PaddingTop = UDim.new(0.05, 0)
	margin.Parent = standingsFrame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.02, 0)
	layout.Parent = standingsFrame
end

local function createResultView(parent: Instance)
	resultView = createView(parent, "ResultView")
	-- Tutto sta lungo i bordi: al centro si deve vedere l'auto.
	local summary = UIElements.createPanel(
		resultView,
		"Summary",
		Vector2.new(0.5, 0),
		UDim2.fromScale(0.5, 0.02),
		UDim2.fromScale(0.4, 0.21),
		COLORS.Coins
	)
	resultTitleLabel = createLabel(
		summary,
		"Title",
		UDim2.fromScale(0.5, 0.05),
		UDim2.fromScale(0.94, 0.26),
		"Body"
	)
	resultDistanceLabel =
		createLabel(summary, "Distance", UDim2.fromScale(0.5, 0.29), UDim2.fromScale(0.94, 0.42))
	resultRarityLabel = createLabel(
		summary,
		"Rarity",
		UDim2.fromScale(0.5, 0.7),
		UDim2.fromScale(0.94, 0.25),
		"Body"
	)

	-- A sinistra, sotto le monete del giocatore.
	resultCoinsFrame = UIElements.createPanel(
		resultView,
		"CoinsPanel",
		Vector2.zero,
		UDim2.fromScale(0.015, 0.13),
		UDim2.fromScale(0.2, 0.22),
		COLORS.Coins
	)
	resultCoinsLabel = createLabel(
		resultCoinsFrame,
		"Coins",
		UDim2.fromScale(0.5, 0.05),
		UDim2.fromScale(0.92, 0.28),
		"Body"
	)
	resultCoinsLabel.TextColor3 = COINS_COLOR
	resultDetailLabel = createLabel(
		resultCoinsFrame,
		"Detail",
		UDim2.fromScale(0.5, 0.33),
		UDim2.fromScale(0.92, 0.62),
		"Note"
	)

	-- A destra.
	resultSouvenirFrame = UIElements.createPanel(
		resultView,
		"SouvenirPanel",
		Vector2.new(1, 0),
		UDim2.fromScale(0.985, 0.02),
		UDim2.fromScale(0.18, 0.34),
		COLORS.Album
	)
	resultSouvenirTile = SouvenirTile.create(
		resultSouvenirFrame,
		"Souvenir",
		UDim2.fromScale(0.5, 0.06),
		UDim2.fromScale(0.9, 0.56)
	)
	resultSouvenirLabel = createLabel(
		resultSouvenirFrame,
		"SouvenirName",
		UDim2.fromScale(0.5, 0.65),
		UDim2.fromScale(0.92, 0.17),
		"Note"
	)
	resultSouvenirDetailLabel = createLabel(
		resultSouvenirFrame,
		"SouvenirDetail",
		UDim2.fromScale(0.5, 0.82),
		UDim2.fromScale(0.92, 0.14),
		"Note"
	)

	-- Sotto il souvenir che l'ha sbloccata.
	resultPaintFrame = UIElements.createPanel(
		resultView,
		"Paint",
		Vector2.new(1, 0),
		UDim2.fromScale(0.985, 0.38),
		UDim2.fromScale(0.18, 0.13),
		RECORD_COLOR
	)
	local paintTitleLabel = createLabel(
		resultPaintFrame,
		"Title",
		UDim2.fromScale(0.5, 0.1),
		UDim2.fromScale(0.92, 0.38),
		"Body"
	)
	paintTitleLabel.Text = Texts.PAINT_UNLOCKED
	paintTitleLabel.TextColor3 = RECORD_COLOR
	resultPaintLabel = createLabel(
		resultPaintFrame,
		"PaintName",
		UDim2.fromScale(0.5, 0.52),
		UDim2.fromScale(0.92, 0.38),
		"Body"
	)

	replayButton = UIElements.createButton(
		resultView,
		"Replay",
		UDim2.fromScale(0.5, 0.79),
		UDim2.fromScale(0.28, 0.13),
		COLORS.Go,
		Texts.REPLAY
	)
	replayButton.Activated:Connect(onReplayActivated)
	local lobbyButton = UIElements.createButton(
		resultView,
		"Lobby",
		UDim2.fromScale(0.115, 0.83),
		UDim2.fromScale(0.2, 0.09),
		COLORS.Queue,
		Texts.TO_LOBBY,
		"Outline",
		"Body"
	)
	lobbyButton.Activated:Connect(onLobbyActivated)
	local inviteButton = UIElements.createButton(
		resultView,
		"Invite",
		UDim2.fromScale(0.885, 0.83),
		UDim2.fromScale(0.2, 0.09),
		COLORS.Friends,
		Texts.PRIVATE_INVITE,
		"Outline",
		"Body"
	)
	inviteButton.Activated:Connect(onInviteActivated)

	createStandings(resultView)

	-- Sotto i pulsanti: l'ultima cosa che si legge prima di rigiocare.
	resultGoalLabel = createLabel(
		resultView,
		"NextGoal",
		UDim2.fromScale(0.5, 0.935),
		UDim2.fromScale(0.9, 0.05),
		"Body"
	)
end

-- Un pulsante della lobby: scuro con il bordo del suo colore, si riempie mentre il suo pannello è aperto.
local function createMenuButton(name: MenuName, icon: string, text: string, color: Color3)
	local order = 0
	for _ in menuButtons do
		order += 1
	end
	local button = UIElements.createButton(
		lobbyView,
		name,
		UDim2.fromScale(0, 0),
		UDim2.fromScale(MENU_SIZE, MENU_SIZE),
		color,
		"",
		"Swatch"
	)
	button.AnchorPoint = Vector2.zero
	button.Position = UDim2.fromScale(MENU_LEFT, MENU_TOP + order * MENU_SPACING)
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.BackgroundColor3 = COLORS.Base
	local border = button:FindFirstChild("Border") :: UIStroke
	border.Color = color
	createLabel(button, "Icon", UDim2.fromScale(0.5, 0.1), UDim2.fromScale(0.8, 0.48)).Text = icon
	local label =
		createLabel(button, "Label", UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.86, 0.22), "Note")
	label.Text = text

	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.96, 0.06)
	badge.Size = UDim2.fromScale(0.24, 0.24)
	badge.BackgroundColor3 = COLORS.Danger
	badge.Visible = false
	badge.Parent = button
	UIElements.addCorner(badge, 0.5)
	UIElements.addBorder(badge, COLORS.Line)

	local menuButton: MenuButton = { button = button, label = label, badge = badge, color = color }
	menuButtons[name] = menuButton
	button.Activated:Connect(function()
		if menuButton.onPressed then
			menuButton.onPressed()
		end
	end)
end

-- In alto a destra, finché la gara non parte.
local function createQueuePanel(parent: Instance)
	queueFrame = UIElements.createPanel(
		parent,
		"Queue",
		Vector2.new(1, 0),
		UDim2.fromScale(0.988, 0.02),
		UDim2.fromScale(0.38, 0.09),
		COLORS.Queue
	)
	queueFrame.Visible = false
	queueLabel = createLabel(
		queueFrame,
		"Text",
		UDim2.fromScale(0.37, 0.14),
		UDim2.fromScale(0.68, 0.72),
		"Note"
	)
	UIElements.createButton(
		queueFrame,
		"Leave",
		UDim2.fromScale(0.86, 0.14),
		UDim2.fromScale(0.23, 0.72),
		COLORS.Danger,
		Texts.LEAVE_QUEUE,
		"Outline",
		"Note"
	).Activated
		:Connect(function()
			if leaveQueueHandler then
				leaveQueueHandler()
			end
		end)
end

-- In lobby i pulsanti delle altre schermate e, in basso, un messaggio che dura poco: per correre si
-- attraversa un arco.
local function createLobbyView(parent: Instance)
	lobbyView = createView(parent, "LobbyView")
	createMenuButton("Album", "📖", Texts.ALBUM, COLORS.Album)
	createMenuButton("Map", "🗺️", Texts.MAP, COLORS.Map)
	createMenuButton("Friends", "👥", Texts.FRIENDS, COLORS.Friends)
	createMenuButton("Settings", "⚙️", Texts.SETTINGS, COLORS.Muted)
	-- Una schermata che non esiste ancora: premendo il pulsante si legge solo che arriverà.
	menuButtons.Settings.label.TextColor3 = COLORS.Muted
	menuButtons.Settings.onPressed = function()
		UIController.showLobbyMessage(Texts.formatComingSoon(Texts.SETTINGS))
	end
	createQueuePanel(lobbyView)
	lobbyMessageFrame = UIElements.createPanel(
		lobbyView,
		"Message",
		Vector2.new(0.5, 1),
		UDim2.fromScale(0.5, 0.97),
		UDim2.fromScale(0.44, 0.09),
		COLORS.Line
	)
	lobbyMessageFrame.Visible = false
	UIElements.addOpenMotion(lobbyMessageFrame)
	lobbyMessageLabel = createLabel(
		lobbyMessageFrame,
		"Text",
		UDim2.fromScale(0.5, 0.1),
		UDim2.fromScale(0.94, 0.8),
		"Body"
	)
end

function UIController.setCharge(holdSeconds: number)
	RaceGauges.setCharge(holdSeconds)
end

-- Semaforo e barra servono solo alla partenza.
function UIController.setStartVisible(isVisible: boolean)
	trafficLight.Visible = isVisible
	RaceGauges.setChargeVisible(isVisible)
end

function UIController.setTrafficLight(litYellowCount: number, isGreen: boolean)
	for index, light in yellowLights do
		light.BackgroundColor3 = if index <= litYellowCount then YELLOW_COLOR else LIGHT_OFF_COLOR
	end
	greenLight.BackgroundColor3 = if isGreen then GREEN_COLOR else LIGHT_OFF_COLOR
	local lightCount = if isGreen then #lightSeconds else litYellowCount
	for index = shownLightCount + 1, lightCount do
		lightSeconds[index] = 0
	end
	if isGreen and shownLightCount < lightCount then
		-- Al verde si gonfiano tutte insieme.
		for index in lightSeconds do
			lightSeconds[index] = 0
		end
	end
	shownLightCount = lightCount
end

-- Metri percorsi, scritti e sulle barre della zona.
function UIController.setDistance(distance: number)
	distanceLabel.Text = Texts.formatDistance(distance)
	ZoneBars.setDistance(distance)
end

local function drawZoneName()
	local scale, opacity = ZoneTransition.getNamePose(zoneNameSeconds)
	zoneNameLabel.Visible = opacity > 0
	zoneNameScale.Scale = scale
	zoneNameLabel.TextTransparency = 1 - opacity
	local stroke = zoneNameLabel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 1 - opacity
	end
	local flashOpacity = ZoneTransition.getFlashOpacity(zoneFlashSeconds)
	if isFlashFull then
		flashOpacity /= FeedbackConfig.ZONE_FLASH_OPACITY
	end
	zoneFlash.Visible = flashOpacity > 0
	zoneFlash.BackgroundTransparency = 1 - flashOpacity
end

-- Copre un attimo tutto lo schermo mentre la telecamera salta altrove.
function UIController.playCut(color: Color3)
	-- Chi ha chiesto a Roblox meno movimento non riceve lampi.
	if GuiService.ReducedMotionEnabled then
		return
	end
	zoneFlash.BackgroundColor3 = color
	zoneFlashSeconds = 0
	isFlashFull = true
	drawZoneName()
end

-- Il nome della zona in cui si è appena entrati, largo quanto lo schermo, e un lampo del suo colore se
-- hasFlash.
function UIController.showZoneName(zone: Types.ZoneData, hasFlash: boolean)
	local color = Color3.fromHex(if zone.portal then zone.portal.glowHex else zone.colorHex)
	zoneNameLabel.Text = Texts.ZONE_NAMES[zone.id]
	zoneNameSeconds = 0
	-- Chi ha chiesto a Roblox meno movimento non riceve lampi.
	if
		hasFlash
		and zoneFlashSeconds >= FeedbackConfig.ZONE_FLASH_GAP_SECONDS
		and not GuiService.ReducedMotionEnabled
	then
		zoneFlash.BackgroundColor3 = color
		zoneFlashSeconds = 0
		isFlashFull = false
	end
	drawZoneName()
end

-- Toglie dalle barre un avversario uscito.
function UIController.removeOpponent(userId: number)
	ZoneBars.removeOpponent(userId)
end

function UIController.setOpponents(userIds: { number })
	ZoneBars.setOpponents(userIds)
end

function UIController.setOpponentDistance(userId: number, distance: number)
	ZoneBars.setOpponentDistance(userId, distance)
end

-- Il record sulle barre della zona, in metri; con 0 non c'è ancora.
function UIController.setRecord(distance: number)
	ZoneBars.setRecord(distance)
end

-- La scritta NUOVO RECORD!, che entra rimbalzando.
function UIController.setRecordMessageVisible(isVisible: boolean)
	recordLabel.Visible = isVisible
	recordSeconds = 0
end

-- Tempo scaduto: il contatore dei metri scatta e diventa d'oro, il contagiri non serve più.
function UIController.playFinish()
	finishSeconds = 0
	distanceLabel.TextColor3 = RECORD_COLOR
	RaceGauges.hideRevs()
end

local function drawOvertakes()
	for _, overtake in overtakeLabels do
		local label = overtake.label
		local x, y, scale, opacity = FeedbackMath.getOvertakePose(overtake.seconds)
		label.Visible = opacity > 0
		label.Position = UDim2.fromScale(0.5 + overtake.side * x, y)
		label.TextTransparency = 1 - opacity
		overtake.scale.Scale = scale
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 1 - opacity
		end
	end
end

-- Il nome di chi si è superato, che scivola indietro. side è -1 se sta a sinistra, 1 se a destra.
function UIController.playOvertake(name: string, side: number)
	lastOvertakeLabel = lastOvertakeLabel % #overtakeLabels + 1
	local overtake = overtakeLabels[lastOvertakeLabel]
	overtake.label.Text = name
	overtake.side = side
	overtake.seconds = 0
	drawOvertakes()
end

function UIController.setTimeLeft(secondsLeft: number)
	timeLabel.Text = Texts.formatTimeLeft(secondsLeft)
end

local function setMessageLift(lift: number)
	messageLabel.Position = UDim2.fromScale(0.5, MESSAGE_TOP + lift)
end

function UIController.showMessage(text: string)
	isRarityCentered = false
	messageScale.Scale = 1
	setMessageLift(0)
	messageLabel.Text = text
	messageLabel.TextColor3 = TEXT_COLOR
end

-- Scrive e ingrandisce la rarità secondo il tempo passato da quando è cambiata.
local function drawRarity(fromRarity: number)
	local rarity = FeedbackMath.getCountedRarity(fromRarity, countTo, raritySeconds)
	local scale = FeedbackMath.getBounceScale(raritySeconds, countTo < fromRarity)
	local text = Texts.formatRarity(rarity)
	local color = UIController.getRarityColor(rarity)
	if countTo < fromRarity then
		-- Mentre scende è rossa, poi prende il suo colore.
		local progress = math.clamp(raritySeconds / FeedbackConfig.BOUNCE_SECONDS, 0, 1)
		color = FAILED_COLOR:Lerp(color, progress ^ 2)
	end
	rarityLabel.Text = text
	rarityLabel.TextColor3 = color
	-- In alto a destra rimbalza la metà: sui numeri lunghi uscirebbe dallo schermo.
	rarityScale.Scale = (1 + scale) / 2
	if isRarityCentered then
		messageLabel.Text = text
		messageLabel.TextColor3 = color
		messageScale.Scale = scale
		setMessageLift(FeedbackMath.getRarityLift(fromRarity, countTo, raritySeconds))
	end
end

local function startCount(fromRarity: number, toRarity: number)
	countFrom = fromRarity
	countTo = toRarity
	raritySeconds = 0
	isRarityCentered = true
	drawRarity(fromRarity)
end

-- La nuova rarità, grande al centro: rimbalza e conta veloce dal valore di prima.
-- Resta anche in alto a destra, sotto il tempo.
function UIController.showRarity(rarity: number)
	startCount(if countFrom then countTo else RaceConfig.MIN_RARITY, rarity)
end

-- Il contagiri si anima appena si clicca, o quando la marcia cambia da sola.
function UIController.playShift(quality: Types.ClickQuality)
	RaceGauges.playShift(quality)
end

-- Va chiamata a ogni fotogramma della corsa.
function UIController.updateBounces(frameSeconds: number)
	raritySeconds += frameSeconds
	recordSeconds += frameSeconds
	zoneNameSeconds += frameSeconds
	zoneFlashSeconds += frameSeconds
	finishSeconds += frameSeconds
	RaceGauges.update(frameSeconds)
	ZoneBars.update(frameSeconds)
	drawZoneName()
	for _, overtake in overtakeLabels do
		overtake.seconds += frameSeconds
	end
	drawOvertakes()
	-- Al traguardo i metri diventano giganti e restano così. A corsa in corso finishSeconds è infinito.
	local growth = if finishSeconds == math.huge
		then 0
		else math.min(finishSeconds / FINISH_GROW_SECONDS, 1)
	distanceScale.Scale = FeedbackMath.getBounceScale(finishSeconds, false)
		* (1 + (FINISH_DISTANCE_SCALE - 1) * growth)
	for index, scale in lightScales do
		lightSeconds[index] += frameSeconds
		scale.Scale = FeedbackMath.getBounceScale(lightSeconds[index], false)
	end
	recordScale.Scale = FeedbackMath.getBounceScale(recordSeconds, false)
	if countFrom then
		drawRarity(countFrom)
	end
end

-- La rarità definitiva, solo in alto a destra: quella grande sta sopra l'auto (LuckShow).
function UIController.showLuck(rarity: number)
	startCount(rarity, rarity)
	UIController.showMessage("")
end

-- Numero della marcia e sua zona verde, da 0 a 1 del contagiri; nil se non si cambia più.
function UIController.setGear(gear: number, zoneStart: number?, zoneEnd: number?)
	RaceGauges.setGear(gear, zoneStart, zoneEnd)
end

-- revs va da 0 a 1, il limitatore.
function UIController.setRevs(revs: number)
	RaceGauges.setRevs(revs)
end

-- Durante un evento molto raro il contagiri non serve più e coprirebbe l'auto.
function UIController.hideRevs()
	RaceGauges.hideRevs()
end

-- La rarità della partenza si mostra a parte, quando la comunica il server.
function UIController.showStartResult(startResult: Types.StartResult, quality: Types.ClickQuality)
	if startResult.hasStarted then
		RaceGauges.playLaunch(quality)
	else
		messageLabel.Text = if startResult.isBurned then Texts.BURNED_START else Texts.MISSED_START
		messageLabel.TextColor3 = FAILED_COLOR
	end
end

-- Riporta tutto com'era prima della partenza.
function UIController.showRace()
	resultView.Visible = false
	lobbyView.Visible = false
	raceView.Visible = true
	RaceGauges.reset()
	ZoneBars.reset()
	countFrom = nil
	raritySeconds = math.huge
	zoneNameSeconds = math.huge
	zoneFlashSeconds = math.huge
	finishSeconds = math.huge
	distanceScale.Scale = 1
	distanceLabel.TextColor3 = TEXT_COLOR
	drawZoneName()
	for _, overtake in overtakeLabels do
		overtake.seconds = math.huge
	end
	drawOvertakes()
	rarityLabel.Text = ""
	recordLabel.Visible = false
	watchChoiceFrame.Visible = false
	UIController.setStartVisible(true)
	UIController.setTrafficLight(0, false)
	UIController.setCharge(0)
	UIController.setDistance(0)
	UIController.setTimeLeft(RaceConfig.DURATION_SECONDS)
	UIController.showMessage(Texts.RACE_READY)
end

local function showCoins(coins: number)
	shownCoins = coins
	coinsLabel.Text = Texts.formatCoins(coins)
end

-- Al primo arrivo le monete compaiono e basta, poi cambiano contando.
local function onDataUpdate(data: Types.PlayerData)
	playerData = data
	for _, handler in dataHandlers do
		handler(data)
	end
	if coinsConnection then
		coinsConnection:Disconnect()
		coinsConnection = nil
	end
	local fromCoins = shownCoins
	if not fromCoins or fromCoins == data.coins then
		showCoins(data.coins)
		return
	end
	local countSeconds = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(frameSeconds: number)
		countSeconds += frameSeconds
		showCoins(FeedbackMath.getCountedCoins(fromCoins, data.coins, countSeconds))
		if countSeconds >= FeedbackConfig.COINS_COUNT_SECONDS then
			connection:Disconnect()
		end
	end)
	coinsConnection = connection
end

-- Il souvenir trovato; nil se la corsa non ne ha dato uno.
local function showSouvenir(souvenir: Types.SouvenirDrop?)
	resultSouvenirFrame.Visible = souvenir ~= nil
	resultSouvenirLabel.Text = ""
	resultSouvenirDetailLabel.Text = ""
	if not souvenir then
		return
	end
	local isNew = souvenir.duplicateCoins == 0
	SouvenirTile.show(resultSouvenirTile, souvenir.souvenirId, souvenir.version)
	resultSouvenirLabel.Text = Texts.formatSouvenir(souvenir)
	resultSouvenirDetailLabel.Text = if isNew
		then Texts.SOUVENIR_NEW
		else Texts.formatDuplicate(souvenir.duplicateCoins)
	resultSouvenirDetailLabel.TextColor3 = if isNew then RECORD_COLOR else COINS_COLOR
end

-- L'annuncio della vernice, sul suo colore; nil se non ne è stata sbloccata una.
local function showUnlockedPaint(paintId: string?)
	local paint = if paintId then SouvenirConfig.getPaint(paintId) else nil
	resultPaintFrame.Visible = paint ~= nil
	if paint then
		resultPaintFrame.BackgroundColor3 = Color3.fromHex(paint.bodyHex)
		resultPaintLabel.Text = Texts.getPaintName(paint.id)
	end
end

function UIController.showResult(title: string, result: Types.RacerResult)
	local rarity, eventId, reward = result.rarity, result.eventId, result.reward
	raceView.Visible = false
	if result.newRecord then
		resultTitleLabel.Text = if result.newRecord == "Lucky"
			then Texts.NEW_LUCKY_RECORD
			else Texts.NEW_RECORD
		resultTitleLabel.TextColor3 = RECORD_COLOR
	else
		resultTitleLabel.Text = title
		resultTitleLabel.TextColor3 = TEXT_COLOR
	end
	resultDistanceLabel.Text = Texts.formatDistance(result.distance)
	local eventName = if eventId then Texts.EVENT_NAMES[eventId] else nil
	local rarityText = if rarity then Texts.formatRarity(rarity) else ""
	resultRarityLabel.Text = if eventName then `{rarityText}  {eventName}` else rarityText
	resultRarityLabel.TextColor3 = if rarity
		then UIController.getRarityColor(rarity)
		else TEXT_COLOR
	resultCoinsLabel.Text = if reward
		then `+{Texts.formatCoins(RewardConfig.getTotalCoins(reward))}`
		else ""
	resultDetailLabel.Text = if reward then Texts.formatRewardDetail(reward) else ""
	resultCoinsFrame.Visible = reward ~= nil
	showSouvenir(result.souvenir)
	showUnlockedPaint(if result.souvenir then result.souvenir.unlockedPaintId else nil)
	resultGoalLabel.Text = if result.nextGoal then Texts.formatGoal(result.nextGoal) else ""
	standingsFrame.Visible = false
	resultView.Visible = true
	selectForGamepad(replayButton)
end

local function showStandings(
	results: { Types.RacerResult },
	ownUserId: number,
	names: { [number]: string }
)
	for _, child in standingsFrame:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for index, result in results do
		local row = createLabel(
			standingsFrame,
			`Row{index}`,
			UDim2.fromScale(0.5, 0),
			UDim2.fromScale(1, STANDING_HEIGHT),
			"Note"
		)
		row.LayoutOrder = index
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if result.userId == ownUserId then RECORD_COLOR else TEXT_COLOR
		row.Text = Texts.formatStanding(
			result.place,
			names[result.userId],
			result.distance,
			result.hasLeft
		)
	end
	standingsFrame.Visible = true
end

-- Il risultato di una gara contro altri: prima di tutto chi ha vinto. results è in ordine di classifica,
-- names va dall'id del giocatore al suo nome.
function UIController.showRankedResult(
	results: { Types.RacerResult },
	ownResult: Types.RacerResult,
	names: { [number]: string },
	mode: Types.RaceMode
)
	UIController.showResult("", ownResult)
	local title, color = Texts.LOSS, FAILED_COLOR
	if ownResult.place == 1 and ownResult.isTied then
		title, color = Texts.DRAW, TEXT_COLOR
	elseif ownResult.place == 1 then
		title, color = Texts.WIN, RECORD_COLOR
	elseif mode == "Multiplayer" then
		title, color = Texts.formatPlace(ownResult.place), TEXT_COLOR
	end
	-- Un nuovo record si annuncia accanto all'esito, non al suo posto.
	resultTitleLabel.Text = if ownResult.newRecord then `{title} {resultTitleLabel.Text}` else title
	resultTitleLabel.TextColor3 = color
	local reward = ownResult.reward
	local paidPlaces = if mode == "Multiplayer" then RewardConfig.getPaidPlaces(#results) else 1
	if ownResult.place > paidPlaces and (not reward or RewardConfig.getTotalCoins(reward) == 0) then
		resultCoinsLabel.Text = ""
		resultCoinsFrame.Visible = true
		resultDetailLabel.Text = if mode == "Multiplayer"
			then Texts.formatPaidPlaces(paidPlaces)
			else Texts.LOSS_NO_COINS
	end
	showStandings(results, ownResult.userId, names)
end

-- Chi non è partito sceglie se continuare a guardare.
function UIController.showWatchChoice()
	watchChoiceFrame.Visible = true
	selectForGamepad(keepWatchingButton)
end

-- Il pannello di chi aspetta una gara; si vede solo in lobby.
function UIController.setQueueVisible(isVisible: boolean)
	queueFrame.Visible = isVisible
end

function UIController.setQueueText(text: string)
	queueLabel.Text = text
end

function UIController.showLobby()
	raceView.Visible = false
	resultView.Visible = false
	lobbyMessageFrame.Visible = false
	lobbyView.Visible = true
end

function UIController.showLobbyMessage(text: string)
	lobbyMessageLabel.Text = text
	lobbyMessageFrame.Visible = true
	lobbyMessageCount += 1
	local messageNumber = lobbyMessageCount
	task.delay(LOBBY_MESSAGE_SECONDS, function()
		-- Se intanto ne è arrivato un altro, a cancellarlo ci pensa il suo.
		if messageNumber == lobbyMessageCount then
			lobbyMessageFrame.Visible = false
		end
	end)
end

function UIController.setReplayHandler(onReplay: () -> ())
	replayHandler = onReplay
end

function UIController.setInviteHandler(onInvite: () -> ())
	inviteHandler = onInvite
end

-- Apre un pannello della lobby come se si premesse il suo pulsante. Va chiamata dopo essere in lobby.
function UIController.openMenu(name: MenuName)
	local onPressed = menuButtons[name].onPressed
	if onPressed then
		onPressed()
	end
end

function UIController.setLobbyHandler(onLobby: () -> ())
	lobbyHandler = onLobby
end

function UIController.setLeaveQueueHandler(onLeaveQueue: () -> ())
	leaveQueueHandler = onLeaveQueue
end

-- Che cosa fa un pulsante della lobby.
function UIController.setMenuHandler(name: MenuName, onPressed: () -> ())
	menuButtons[name].onPressed = onPressed
end

-- Il pallino rosso su un pulsante della lobby.
function UIController.setMenuBadge(name: MenuName, isVisible: boolean)
	menuButtons[name].badge.Visible = isVisible
end

-- I pannelli a scomparsa della lobby: aprendone uno si chiudono gli altri. name è il pulsante che lo
-- apre, se c'è: resta acceso finché il pannello è aperto.
function UIController.addExclusivePanel(panel: Frame, name: MenuName?)
	table.insert(exclusivePanels, panel)
	UIElements.addOpenMotion(panel)
	local menuButton = if name then menuButtons[name] else nil
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if menuButton then
			menuButton.button.BackgroundColor3 = if panel.Visible
				then menuButton.color
				else COLORS.Base
		end
		local selected = GuiService.SelectedObject
		if not panel.Visible and selected and selected:IsDescendantOf(panel) then
			GuiService.SelectedObject = nil
		end
		if panel.Visible then
			for _, otherPanel in exclusivePanels do
				if otherPanel ~= panel then
					otherPanel.Visible = false
				end
			end
		end
	end)
end

-- Ciò che si mette qui dentro si vede solo in lobby.
function UIController.getLobbyView(): Frame
	return lobbyView
end

-- Riceve i dati del giocatore ogni volta che cambiano, e subito quelli già arrivati.
function UIController.addDataHandler(onData: (data: Types.PlayerData) -> ())
	table.insert(dataHandlers, onData)
	if playerData then
		onData(playerData)
	end
end

function UIController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "RaceGui"
	screen.ResetOnSpawn = false

	raceView = createView(screen, "RaceView")
	zoneFlash = Instance.new("Frame")
	zoneFlash.Name = "ZoneFlash"
	-- Sotto a tutte le scritte, e più alto dello schermo per coprire anche la barra di Roblox.
	zoneFlash.ZIndex = 0
	zoneFlash.AnchorPoint = Vector2.new(0.5, 0.5)
	zoneFlash.Position = UDim2.fromScale(0.5, 0.5)
	zoneFlash.Size = UDim2.new(1, 400, 1, 400)
	zoneFlash.BorderSizePixel = 0
	zoneFlash.Visible = false
	zoneFlash.Parent = raceView
	-- Tra la distanza e la rarità al centro, dove alla partenza sta il semaforo.
	zoneNameLabel =
		createLabel(raceView, "ZoneName", UDim2.fromScale(0.5, 0.235), UDim2.fromScale(0.86, 0.125))
	-- Così la scritta può superare i 100 punti e riempire lo schermo.
	zoneNameLabel.RichText = true
	zoneNameLabel.Visible = false
	zoneNameScale = createScale(zoneNameLabel)
	distanceLabel =
		createLabel(raceView, "Distance", UDim2.fromScale(0.5, 0.02), UDim2.fromScale(0.5, 0.16))
	distanceScale = createScale(distanceLabel)
	for index = 1, RaceConfig.MULTIPLAYER_MAX_RACERS - 1 do
		local label = createLabel(
			raceView,
			"Overtake",
			UDim2.fromScale(0.5, 0.46),
			UDim2.fromScale(0.24, 0.07)
		)
		label.Visible = false
		overtakeLabels[index] =
			{ label = label, scale = createScale(label), side = 1, seconds = math.huge }
	end
	local timePanel = UIElements.createPanel(
		raceView,
		"TimePanel",
		Vector2.new(1, 0),
		UDim2.fromScale(0.988, 0.02),
		UDim2.fromScale(0.15, 0.09),
		COLORS.Garage
	)
	timeLabel = createLabel(
		timePanel,
		"Time",
		UDim2.fromScale(0.5, 0.08),
		UDim2.fromScale(0.9, 0.84),
		"Title"
	)
	rarityLabel =
		createLabel(raceView, "Rarity", UDim2.fromScale(0.85, 0.125), UDim2.fromScale(0.28, 0.06))
	messageLabel = createLabel(
		raceView,
		"Message",
		UDim2.fromScale(0.5, MESSAGE_TOP),
		UDim2.fromScale(0.8, 0.12)
	)
	recordLabel =
		createLabel(raceView, "Record", UDim2.fromScale(0.5, 0.59), UDim2.fromScale(0.7, 0.1))
	recordLabel.Text = Texts.NEW_RECORD
	recordLabel.TextColor3 = RECORD_COLOR
	recordLabel.Visible = false
	recordScale = createScale(recordLabel)
	ZoneBars.create(raceView)
	messageScale = createScale(messageLabel)
	rarityScale = createScale(rarityLabel)
	createTrafficLight(raceView)
	RaceGauges.create(raceView)
	createWatchChoice(raceView)
	createResultView(screen)
	createLobbyView(screen)
	local coinsPanel = UIElements.createPanel(
		screen,
		"CoinsPanel",
		Vector2.zero,
		UDim2.fromScale(MENU_LEFT, 0.02),
		UDim2.fromScale(0.2, 0.08),
		COINS_COLOR
	)
	coinsLabel = createLabel(
		coinsPanel,
		"Coins",
		UDim2.fromScale(0.5, 0.1),
		UDim2.fromScale(0.92, 0.8),
		"Body"
	)
	coinsLabel.TextColor3 = COINS_COLOR
	coinsLabel.Text = Texts.DATA_LOADING
	Remotes.DataUpdate.OnClientEvent:Connect(onDataUpdate)

	screen.Parent = playerGui
end

return UIController

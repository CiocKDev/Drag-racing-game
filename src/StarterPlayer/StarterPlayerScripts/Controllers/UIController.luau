--!strict
-- Interfaccia della corsa: semaforo, carica del motore, contagiri, rarità, distanza, mappa e
-- tempo rimasto.
-- A fine corsa, schermata del risultato con RIGIOCA e VAI ALLA LOBBY; contro altri, anche la classifica.
-- In lobby, il pannello di chi è in coda.
-- In alto a sinistra, sempre, le monete.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local FriendRaceRules = require(ReplicatedStorage.Shared.FriendRaceRules)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local RewardConfig = require(ReplicatedStorage.Shared.RewardConfig)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local SouvenirTile = require(script.Parent.SouvenirTile)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)
local ZoneTransition = require(ReplicatedStorage.Shared.ZoneTransition)

local Remotes = ReplicatedStorage.Remotes
local createLabel = UIElements.createLabel

local LIGHT_OFF_COLOR = Color3.fromRGB(55, 55, 55)
local YELLOW_COLOR = Color3.fromRGB(255, 200, 0)
local GREEN_COLOR = Color3.fromRGB(40, 230, 80)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

local FAILED_COLOR = Color3.fromRGB(255, 75, 70)
local GAUGE_COLOR = Color3.fromRGB(60, 70, 110)
-- Quanto trema la lancetta sul limitatore, in parti di barra.
local LIMITER_SHAKE = 0.03
local CHARGE_FAR_COLOR = Color3.fromRGB(60, 70, 110)
local CHARGE_NEAR_COLOR = Color3.fromRGB(70, 225, 95)
local CHARGE_IDEAL_COLOR = Color3.fromRGB(255, 225, 60)

-- Dove sta la scritta al centro, in parti di schermo dall'alto.
local MESSAGE_TOP = 0.365

local REPLAY_COLOR = Color3.fromRGB(40, 190, 80)
local LOBBY_COLOR = Color3.fromRGB(70, 110, 230)
-- Altezza di una riga della classifica, in parti del suo riquadro.
local STANDING_HEIGHT = 0.18
-- Dove stanno i visi degli avversari, in larghezze della barra della mappa: ai lati, perché chi è
-- vicino in classifica finirebbe sotto il segno del giocatore.
local OPPONENT_OFFSETS = { -0.6, 1.6, -1.65, 2.65 }
-- I loro bordi, uno a testa.
-- Quanto si ingrandiscono i metri allo scadere, e in quanto tempo.
local FINISH_DISTANCE_SCALE = 1.7 -- provvisorio
local FINISH_GROW_SECONDS = 0.35 -- provvisorio

local OPPONENT_COLORS = {
	Color3.fromRGB(255, 75, 70),
	Color3.fromRGB(70, 160, 255),
	Color3.fromRGB(70, 225, 95),
	Color3.fromRGB(255, 140, 40),
}
local QUEUE_COLOR = Color3.fromRGB(40, 45, 80)
local INVITE_COLOR = Color3.fromRGB(230, 120, 200)
-- Colore di chi è scelto nell'elenco degli inviti.
local PICKED_COLOR = Color3.fromRGB(70, 110, 230)
local LOBBY_MESSAGE_SECONDS = 3
-- Pulsanti delle altre schermate, in colonna sotto le monete.
local MENU_TOP = 0.25
local MENU_SPACING = 0.095
local ALBUM_COLOR = Color3.fromRGB(150, 85, 225)
local MAP_COLOR = Color3.fromRGB(30, 160, 175)
local MENU_OFF_COLOR = Color3.fromRGB(70, 70, 85)
local MENU_OFF_TEXT_COLOR = Color3.fromRGB(165, 165, 180)
local COINS_COLOR = Color3.fromRGB(255, 210, 60)
local RECORD_COLOR = Color3.fromRGB(255, 200, 40)

-- Contiene tutto ciò che si vede durante la corsa.
local raceView: Frame
local distanceLabel: TextLabel
local zoneLabel: TextLabel
local timeLabel: TextLabel
local rarityLabel: TextLabel
local messageLabel: TextLabel
local eventLabel: TextLabel
local recordLabel: TextLabel
-- Attraversando un portale: nome della zona e lampo su tutto lo schermo.
local zoneNameLabel: TextLabel
local zoneFlash: Frame
local mapBar: Frame
local mapPlayerMarker: Frame
-- Gli avversari sulla mappa, per id del giocatore.
local opponentMarkers: { [number]: ImageLabel } = {}
local mapRecordMarker: Frame
local trafficLight: Frame
local yellowLights: { Frame } = {}
local greenLight: Frame
local chargeBar: Frame
local chargeNeedle: Frame
local revGauge: Frame
local revNeedle: Frame
local greenZone: Frame
local gearLabel: TextLabel
local resultView: Frame
local resultTitleLabel: TextLabel
local resultDistanceLabel: TextLabel
local resultRarityLabel: TextLabel
local resultEventLabel: TextLabel
local resultCoinsLabel: TextLabel
local resultDetailLabel: TextLabel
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
-- La gara tra amici in lobby: chi c'è, e i pulsanti per invitare, entrare, avviare e uscire.
local privateFrame: Frame
local privateLabel: TextLabel
local privateInviteButton: TextButton
local privateJoinButton: TextButton
local privateStartButton: TextButton
local privateLeaveButton: TextButton
local privateJoinHandler: (() -> ())? = nil
local privateStartHandler: (() -> ())? = nil
local sendInvitesHandler: ((players: { Player }) -> ())? = nil
-- Elenco per invitare: chi è scelto, e chi è scelto nel pannello aperto.
local invitePanel: Frame
local inviteList: ScrollingFrame
local invitePicked: { [Player]: boolean } = {}
local lobbyView: Frame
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
-- Gli ultimi dati arrivati dal server; nil finché non arrivano.
local playerData: Types.PlayerData? = nil
local dataHandlers: { (data: Types.PlayerData) -> () } = {}
local albumHandler: (() -> ())? = nil
local mapHandler: (() -> ())? = nil
-- Le schermate della lobby che occupano lo stesso posto.
local exclusivePanels: { Frame } = {}

local messageScale: UIScale
local rarityScale: UIScale
local gearScale: UIScale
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
-- Secondi dall'ultima rarità e dall'ultimo cambio: servono a contare e a rimbalzare.
local raritySeconds = math.huge
local gearSeconds = math.huge
local recordSeconds = math.huge
local zoneNameSeconds = math.huge
local finishSeconds = math.huge
local zoneFlashSeconds = math.huge
-- true se al centro c'è la rarità, e non un messaggio.
local isRarityCentered = false

local UIController = {}

local function getRarityColor(rarity: number): Color3
	local color = TEXT_COLOR
	for _, tier in RaceConfig.RARITY_TIERS do
		if rarity >= tier.minRarity then
			color = Color3.fromHex(tier.colorHex)
		end
	end
	return color
end

local function createScale(label: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return scale
end

local function createLight(parent: Instance, order: number): Frame
	-- Il posto resta fermo: se si gonfiasse lui, sposterebbe le altre luci.
	local slot = Instance.new("Frame")
	slot.Name = `Light{order}`
	slot.LayoutOrder = order
	slot.Size = UDim2.fromScale(0.8, 0.8)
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
	lightScales[order] = createScale(light)
	lightSeconds[order] = math.huge

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = light
	return light
end

local function createTrafficLight(parent: Instance)
	local lightCount = RaceConfig.YELLOW_LIGHT_COUNT + 1

	trafficLight = Instance.new("Frame")
	trafficLight.Name = "TrafficLight"
	trafficLight.AnchorPoint = Vector2.new(0.5, 0)
	trafficLight.Position = UDim2.fromScale(0.5, 0.235)
	trafficLight.Size = UDim2.fromScale(0.12 * lightCount, 0.12)
	trafficLight.SizeConstraint = Enum.SizeConstraint.RelativeYY
	trafficLight.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	trafficLight.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = trafficLight

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = trafficLight

	for index = 1, RaceConfig.YELLOW_LIGHT_COUNT do
		table.insert(yellowLights, createLight(trafficLight, index))
	end
	greenLight = createLight(trafficLight, lightCount)
end

-- Barra orizzontale in basso al centro, con una lancetta che la percorre.
local function createGauge(parent: Instance, name: string, size: UDim2): (Frame, Frame)
	local gauge = Instance.new("Frame")
	gauge.Name = name
	gauge.AnchorPoint = Vector2.new(0.5, 1)
	gauge.Position = UDim2.fromScale(0.5, 0.94)
	gauge.Size = size
	gauge.BorderSizePixel = 0
	gauge.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Parent = gauge

	local needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.ZIndex = 3
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0, 0.5)
	needle.Size = UDim2.new(0, 4, 1.6, 0)
	needle.BackgroundColor3 = TEXT_COLOR
	needle.BorderSizePixel = 0
	needle.Parent = gauge

	local needleStroke = Instance.new("UIStroke")
	needleStroke.Thickness = 2
	needleStroke.Parent = needle
	return gauge, needle
end

-- Barra della carica: più il colore è caldo, più ci si avvicina al momento esatto.
-- La lancetta mostra quanto si è tenuto premuto.
local function createChargeBar(parent: Instance)
	chargeBar, chargeNeedle = createGauge(parent, "ChargeBar", UDim2.fromScale(0.4, 0.06))
	chargeBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

	local ideal = RaceConfig.IDEAL_HOLD_SECONDS / RaceConfig.BURN_HOLD_SECONDS
	local range = RaceConfig.HOLD_RANGE_SECONDS / RaceConfig.BURN_HOLD_SECONDS
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, CHARGE_FAR_COLOR),
		ColorSequenceKeypoint.new(ideal - range, CHARGE_FAR_COLOR),
		ColorSequenceKeypoint.new(ideal - range * 0.3, CHARGE_NEAR_COLOR),
		ColorSequenceKeypoint.new(ideal, CHARGE_IDEAL_COLOR),
		ColorSequenceKeypoint.new(ideal + range * 0.3, CHARGE_NEAR_COLOR),
		ColorSequenceKeypoint.new(1, FAILED_COLOR),
	})
	gradient.Parent = chargeBar
end

-- Contagiri: si clicca quando la lancetta è nella zona verde, il più vicino possibile al centro.
local function createRevGauge(parent: Instance)
	revGauge, revNeedle = createGauge(parent, "RevGauge", UDim2.fromScale(0.6, 0.09))
	revGauge.BackgroundColor3 = GAUGE_COLOR
	revGauge.Visible = false

	greenZone = Instance.new("Frame")
	greenZone.Name = "GreenZone"
	greenZone.BackgroundColor3 = CHARGE_NEAR_COLOR
	greenZone.BorderSizePixel = 0
	greenZone.Parent = revGauge

	local center = Instance.new("Frame")
	center.Name = "Center"
	center.ZIndex = 2
	center.AnchorPoint = Vector2.new(0.5, 0)
	center.Position = UDim2.fromScale(0.5, 0)
	center.Size = UDim2.fromScale(RaceConfig.PERFECT_ZONE_SHARE, 1)
	center.BackgroundColor3 = CHARGE_IDEAL_COLOR
	center.BorderSizePixel = 0
	center.Parent = greenZone

	gearLabel = createLabel(revGauge, "Gear", UDim2.fromScale(0.5, -1.7), UDim2.fromScale(0.2, 1.5))
end

-- Barra verticale a sinistra: il via in basso, la fine della strada in alto.
local function createMapBar(parent: Instance)
	mapBar = Instance.new("Frame")
	mapBar.Name = "MapBar"
	mapBar.Position = UDim2.fromScale(0.035, 0.16)
	mapBar.Size = UDim2.fromScale(0.016, 0.76)
	mapBar.BorderSizePixel = 0
	mapBar.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = mapBar

	local zoneStart = 0
	for _, zone in ZoneConfig.ZONES do
		local bottom = ZoneConfig.getMapPosition(zoneStart)
		zoneStart += zone.length
		local top = ZoneConfig.getMapPosition(zoneStart)
		local segment = Instance.new("Frame")
		segment.Name = zone.id
		segment.Position = UDim2.fromScale(0, 1 - top)
		segment.Size = UDim2.fromScale(1, top - bottom)
		segment.BackgroundColor3 = Color3.fromHex(zone.colorHex)
		segment.BorderSizePixel = 0
		segment.Parent = mapBar
	end

	mapRecordMarker = Instance.new("Frame")
	mapRecordMarker.Name = "Record"
	mapRecordMarker.ZIndex = 2
	mapRecordMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	mapRecordMarker.Size = UDim2.new(1.8, 0, 0, 5)
	mapRecordMarker.BackgroundColor3 = RECORD_COLOR
	mapRecordMarker.BorderSizePixel = 0
	mapRecordMarker.Visible = false
	mapRecordMarker.Parent = mapBar

	local markerStroke = Instance.new("UIStroke")
	markerStroke.Thickness = 2
	markerStroke.Parent = mapRecordMarker

	local label =
		createLabel(mapRecordMarker, "Label", UDim2.fromScale(2.5, 0.5), UDim2.new(2.6, 0, 0, 22))
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = RECORD_COLOR
	label.Text = Texts.RECORD

	mapPlayerMarker = Instance.new("Frame")
	mapPlayerMarker.Name = "Player"
	-- Sopra gli avversari.
	mapPlayerMarker.ZIndex = 4
	mapPlayerMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	mapPlayerMarker.Size = UDim2.fromScale(1.3, 1.3)
	mapPlayerMarker.SizeConstraint = Enum.SizeConstraint.RelativeXX
	mapPlayerMarker.BackgroundColor3 = TEXT_COLOR
	mapPlayerMarker.Parent = mapBar

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = mapPlayerMarker

	local playerStroke = Instance.new("UIStroke")
	playerStroke.Thickness = 3
	playerStroke.Parent = mapPlayerMarker
end

local function getMapBarPosition(distance: number): UDim2
	return UDim2.fromScale(0.5, 1 - ZoneConfig.getMapPosition(distance))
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
		UDim2.fromScale(0.66, 0.74),
		UDim2.fromScale(0.3, 0.13),
		REPLAY_COLOR,
		Texts.KEEP_WATCHING
	)
	keepWatchingButton.Activated:Connect(function()
		watchChoiceFrame.Visible = false
		GuiService.SelectedObject = nil
	end)
	UIElements.createButton(
		watchChoiceFrame,
		"Lobby",
		UDim2.fromScale(0.34, 0.74),
		UDim2.fromScale(0.3, 0.13),
		LOBBY_COLOR,
		Texts.TO_LOBBY
	).Activated
		:Connect(onLobbyActivated)
end

local function createStandings(parent: Instance)
	standingsFrame = createView(parent, "Standings")
	-- A sinistra, di fronte al souvenir.
	standingsFrame.Position = UDim2.fromScale(0.02, 0.2)
	standingsFrame.Size = UDim2.fromScale(0.27, 0.36)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.02, 0)
	layout.Parent = standingsFrame
end

local function createResultView(parent: Instance)
	resultView = createView(parent, "ResultView")
	resultTitleLabel =
		createLabel(resultView, "Title", UDim2.fromScale(0.5, 0.05), UDim2.fromScale(0.56, 0.09))
	resultDistanceLabel =
		createLabel(resultView, "Distance", UDim2.fromScale(0.5, 0.14), UDim2.fromScale(0.8, 0.2))
	resultRarityLabel =
		createLabel(resultView, "Rarity", UDim2.fromScale(0.5, 0.34), UDim2.fromScale(0.8, 0.09))
	resultEventLabel =
		createLabel(resultView, "Event", UDim2.fromScale(0.5, 0.43), UDim2.fromScale(0.8, 0.09))
	resultCoinsLabel =
		createLabel(resultView, "Coins", UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.8, 0.1))
	resultCoinsLabel.TextColor3 = COINS_COLOR
	resultDetailLabel =
		createLabel(resultView, "Detail", UDim2.fromScale(0.5, 0.64), UDim2.fromScale(0.8, 0.05))

	-- A destra, accanto alla distanza.
	resultSouvenirTile = SouvenirTile.create(
		resultView,
		"Souvenir",
		UDim2.fromScale(0.86, 0.2),
		UDim2.fromScale(0.2, 0.24)
	)
	resultSouvenirLabel = createLabel(
		resultView,
		"SouvenirName",
		UDim2.fromScale(0.86, 0.455),
		UDim2.fromScale(0.25, 0.05)
	)
	resultSouvenirDetailLabel = createLabel(
		resultView,
		"SouvenirDetail",
		UDim2.fromScale(0.86, 0.51),
		UDim2.fromScale(0.25, 0.045)
	)

	-- In basso a destra, di fronte a VAI ALLA LOBBY.
	resultPaintFrame = Instance.new("Frame")
	resultPaintFrame.Name = "Paint"
	resultPaintFrame.AnchorPoint = Vector2.new(0.5, 0)
	resultPaintFrame.Position = UDim2.fromScale(0.84, 0.73)
	resultPaintFrame.Size = UDim2.fromScale(0.27, 0.17)
	resultPaintFrame.Parent = resultView
	UIElements.addCorner(resultPaintFrame, 0.2)
	local paintStroke = Instance.new("UIStroke")
	paintStroke.Thickness = 4
	paintStroke.Color = RECORD_COLOR
	paintStroke.Parent = resultPaintFrame
	local paintTitleLabel = createLabel(
		resultPaintFrame,
		"Title",
		UDim2.fromScale(0.5, 0.1),
		UDim2.fromScale(0.92, 0.38)
	)
	paintTitleLabel.Text = Texts.PAINT_UNLOCKED
	paintTitleLabel.TextColor3 = RECORD_COLOR
	resultPaintLabel = createLabel(
		resultPaintFrame,
		"PaintName",
		UDim2.fromScale(0.5, 0.52),
		UDim2.fromScale(0.92, 0.38)
	)

	replayButton = UIElements.createButton(
		resultView,
		"Replay",
		UDim2.fromScale(0.5, 0.73),
		UDim2.fromScale(0.36, 0.17),
		REPLAY_COLOR,
		Texts.REPLAY
	)
	replayButton.Activated:Connect(onReplayActivated)
	local lobbyButton = UIElements.createButton(
		resultView,
		"Lobby",
		UDim2.fromScale(0.17, 0.755),
		UDim2.fromScale(0.24, 0.12),
		LOBBY_COLOR,
		Texts.TO_LOBBY
	)
	lobbyButton.Activated:Connect(onLobbyActivated)

	createStandings(resultView)

	-- Sotto i pulsanti: l'ultima cosa che si legge prima di rigiocare.
	resultGoalLabel =
		createLabel(resultView, "NextGoal", UDim2.fromScale(0.5, 0.92), UDim2.fromScale(0.9, 0.06))
end

local function createMenuButton(
	index: number,
	name: string,
	text: string,
	color: Color3
): TextButton
	return UIElements.createButton(
		lobbyView,
		name,
		UDim2.fromScale(0.09, MENU_TOP + (index - 1) * MENU_SPACING),
		UDim2.fromScale(0.14, 0.08),
		color,
		text
	)
end

-- Una schermata che non esiste ancora: il pulsante è spento e premendolo dice solo che arriverà.
local function createComingSoonButton(index: number, name: string, text: string)
	local button = createMenuButton(index, name, text, MENU_OFF_COLOR)
	button.TextColor3 = MENU_OFF_TEXT_COLOR
	button.AutoButtonColor = false
	button.Activated:Connect(function()
		UIController.showLobbyMessage(Texts.formatComingSoon(text))
	end)
end

-- In alto al centro, finché la gara non parte.
local function createQueuePanel(parent: Instance)
	queueFrame = Instance.new("Frame")
	queueFrame.Name = "Queue"
	queueFrame.AnchorPoint = Vector2.new(0.5, 0)
	queueFrame.Position = UDim2.fromScale(0.5, 0.02)
	queueFrame.Size = UDim2.fromScale(0.46, 0.11)
	queueFrame.BackgroundColor3 = QUEUE_COLOR
	queueFrame.Visible = false
	queueFrame.Parent = parent
	UIElements.addCorner(queueFrame, 0.25)
	queueLabel =
		createLabel(queueFrame, "Text", UDim2.fromScale(0.36, 0.2), UDim2.fromScale(0.64, 0.6))
	UIElements.createButton(
		queueFrame,
		"Leave",
		UDim2.fromScale(0.85, 0.12),
		UDim2.fromScale(0.25, 0.76),
		FAILED_COLOR,
		Texts.LEAVE_QUEUE
	).Activated
		:Connect(function()
			if leaveQueueHandler then
				leaveQueueHandler()
			end
		end)
end

-- Sotto il pannello della coda: la gara tra amici. I pulsanti che servono dipendono da chi siamo.
local function createPrivatePanel(parent: Instance)
	privateFrame = Instance.new("Frame")
	privateFrame.Name = "PrivateRace"
	privateFrame.AnchorPoint = Vector2.new(0.5, 0)
	privateFrame.Position = UDim2.fromScale(0.5, 0.15)
	privateFrame.Size = UDim2.fromScale(0.46, 0.15)
	privateFrame.BackgroundColor3 = QUEUE_COLOR
	privateFrame.Parent = parent
	UIElements.addCorner(privateFrame, 0.2)
	privateLabel =
		createLabel(privateFrame, "Text", UDim2.fromScale(0.5, 0.05), UDim2.fromScale(0.9, 0.36))
	privateJoinButton = UIElements.createButton(
		privateFrame,
		"Join",
		UDim2.fromScale(0.2, 0.5),
		UDim2.fromScale(0.2, 0.38),
		LOBBY_COLOR,
		Texts.PRIVATE_JOIN
	)
	privateStartButton = UIElements.createButton(
		privateFrame,
		"Start",
		UDim2.fromScale(0.4, 0.5),
		UDim2.fromScale(0.2, 0.38),
		REPLAY_COLOR,
		Texts.PRIVATE_START
	)
	privateLeaveButton = UIElements.createButton(
		privateFrame,
		"Leave",
		UDim2.fromScale(0.6, 0.5),
		UDim2.fromScale(0.2, 0.38),
		FAILED_COLOR,
		Texts.LEAVE_QUEUE
	)
	privateInviteButton = UIElements.createButton(
		privateFrame,
		"Invite",
		UDim2.fromScale(0.8, 0.5),
		UDim2.fromScale(0.2, 0.38),
		INVITE_COLOR,
		Texts.PRIVATE_INVITE
	)
	privateJoinButton.Activated:Connect(function()
		if privateJoinHandler then
			privateJoinHandler()
		end
	end)
	privateStartButton.Activated:Connect(function()
		if privateStartHandler then
			privateStartHandler()
		end
	end)
	privateLeaveButton.Activated:Connect(function()
		if leaveQueueHandler then
			leaveQueueHandler()
		end
	end)
	privateInviteButton.Activated:Connect(function()
		UIController.openInvitePanel()
	end)
end

-- Il pannello per scegliere gli amici: un pulsante per ognuno nel server, da accendere.
local function createInvitePanel(parent: Instance)
	invitePanel = Instance.new("Frame")
	invitePanel.Name = "InvitePanel"
	invitePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	invitePanel.Position = UDim2.fromScale(0.5, 0.5)
	invitePanel.Size = UDim2.fromScale(0.4, 0.62)
	invitePanel.BackgroundColor3 = QUEUE_COLOR
	invitePanel.Visible = false
	invitePanel.Parent = parent
	UIElements.addCorner(invitePanel, 0.06)
	createLabel(invitePanel, "Title", UDim2.fromScale(0.5, 0.03), UDim2.fromScale(0.9, 0.09)).Text =
		Texts.PRIVATE_PICK
	inviteList = Instance.new("ScrollingFrame")
	inviteList.Name = "List"
	inviteList.AnchorPoint = Vector2.new(0.5, 0)
	inviteList.Position = UDim2.fromScale(0.5, 0.16)
	inviteList.Size = UDim2.fromScale(0.9, 0.62)
	inviteList.BackgroundTransparency = 1
	inviteList.BorderSizePixel = 0
	inviteList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	inviteList.CanvasSize = UDim2.fromScale(0, 0)
	inviteList.ScrollBarThickness = 6
	inviteList.Parent = invitePanel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = inviteList
	local sendButton = UIElements.createButton(
		invitePanel,
		"Send",
		UDim2.fromScale(0.3, 0.84),
		UDim2.fromScale(0.36, 0.11),
		INVITE_COLOR,
		Texts.PRIVATE_SEND_INVITES
	)
	sendButton.Activated:Connect(UIController.sendInvites)
	local closeButton = UIElements.createButton(
		invitePanel,
		"Close",
		UDim2.fromScale(0.7, 0.84),
		UDim2.fromScale(0.36, 0.11),
		FAILED_COLOR,
		Texts.PRIVATE_CLOSE
	)
	closeButton.Activated:Connect(function()
		invitePanel.Visible = false
	end)
end

-- In lobby un messaggio che dura poco e i pulsanti delle altre schermate: per correre si attraversa
-- un arco.
local function createLobbyView(parent: Instance)
	lobbyView = createView(parent, "LobbyView")
	lobbyMessageLabel =
		createLabel(lobbyView, "Message", UDim2.fromScale(0.5, 0.14), UDim2.fromScale(0.7, 0.08))
	createMenuButton(1, "Album", Texts.ALBUM, ALBUM_COLOR).Activated:Connect(function()
		if albumHandler then
			albumHandler()
		end
	end)
	createMenuButton(2, "Map", Texts.MAP, MAP_COLOR).Activated:Connect(function()
		if mapHandler then
			mapHandler()
		end
	end)
	createComingSoonButton(3, "Settings", Texts.SETTINGS)
	createQueuePanel(lobbyView)
	createPrivatePanel(lobbyView)
	createInvitePanel(lobbyView)
end

-- Pannello della gara tra amici. names nil: nessuna gara aperta per noi, si può invitare.
function UIController.setPrivateRace(names: { string }?, isMember: boolean, isHost: boolean)
	if not names then
		privateLabel.Text = ""
		privateInviteButton.Visible = true
		privateJoinButton.Visible = false
		privateStartButton.Visible = false
		privateLeaveButton.Visible = false
		return
	end
	privateLabel.Text = Texts.formatPrivateRace(names, isMember)
	privateInviteButton.Visible = false
	privateJoinButton.Visible = not isMember
	privateStartButton.Visible = isHost and #names >= FriendRaceRules.MIN_RACERS
	privateLeaveButton.Visible = isMember
end

-- Chi si è aperto con il pulsante INVITA: sceglie tra chi c'è nel server.
function UIController.openInvitePanel()
	for _, child in inviteList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	invitePicked = {}
	local localPlayer = Players.LocalPlayer
	local others = 0
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer then
			others += 1
			local row = UIElements.createButton(
				inviteList,
				player.Name,
				UDim2.fromScale(0, 0),
				UDim2.fromScale(1, 0.13),
				QUEUE_COLOR,
				player.DisplayName
			)
			row.Activated:Connect(function()
				local picked = not invitePicked[player]
				invitePicked[player] = if picked then true else nil
				row.BackgroundColor3 = if picked then PICKED_COLOR else QUEUE_COLOR
			end)
		end
	end
	if others == 0 then
		UIController.showLobbyMessage(Texts.PRIVATE_NOBODY)
		return
	end
	invitePanel.Visible = true
end

-- Invia gli inviti scelti; la gara la crea il controller, che ha anche il server.
function UIController.sendInvites()
	local chosen: { Player } = {}
	for player in invitePicked do
		if player.Parent == Players then
			table.insert(chosen, player)
		end
	end
	if #chosen < 1 or #chosen > FriendRaceRules.MAX_INVITES then
		UIController.showLobbyMessage(Texts.PRIVATE_PICK)
		return
	end
	invitePanel.Visible = false
	if sendInvitesHandler then
		sendInvitesHandler(chosen)
	end
end

function UIController.setPrivateHandlers(
	onJoin: () -> (),
	onStart: () -> (),
	onSendInvites: (players: { Player }) -> ()
)
	privateJoinHandler = onJoin
	privateStartHandler = onStart
	sendInvitesHandler = onSendInvites
end

function UIController.setCharge(holdSeconds: number)
	local fraction = math.clamp(holdSeconds / RaceConfig.BURN_HOLD_SECONDS, 0, 1)
	chargeNeedle.Position = UDim2.fromScale(fraction, 0.5)
end

-- Semaforo e barra servono solo alla partenza.
function UIController.setStartVisible(isVisible: boolean)
	trafficLight.Visible = isVisible
	chargeBar.Visible = isVisible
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

-- Metri percorsi e nome della zona in cui ci si trova.
function UIController.setDistance(distance: number)
	distanceLabel.Text = Texts.formatDistance(distance)
	zoneLabel.Text = Texts.ZONE_NAMES[ZoneConfig.getZoneAt(distance).id]
	mapPlayerMarker.Position = getMapBarPosition(distance)
end

local function drawZoneName()
	local scale, opacity = ZoneTransition.getNamePose(zoneNameSeconds)
	zoneNameLabel.Visible = opacity > 0
	-- Lo stesso nome in piccolo, subito sopra, sarebbe un doppione.
	zoneLabel.Visible = opacity <= 0
	zoneNameScale.Scale = scale
	zoneNameLabel.TextTransparency = 1 - opacity
	local stroke = zoneNameLabel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 1 - opacity
	end
	local flashOpacity = ZoneTransition.getFlashOpacity(zoneFlashSeconds)
	zoneFlash.Visible = flashOpacity > 0
	zoneFlash.BackgroundTransparency = 1 - flashOpacity
end

-- Il nome della zona in cui si è appena entrati, largo quanto lo schermo, e un lampo del suo colore.
function UIController.showZoneName(zone: Types.ZoneData)
	local color = Color3.fromHex(if zone.portal then zone.portal.glowHex else zone.colorHex)
	zoneNameLabel.Text = Texts.ZONE_NAMES[zone.id]
	zoneNameSeconds = 0
	-- Chi ha chiesto a Roblox meno movimento non riceve lampi.
	if
		zoneFlashSeconds >= FeedbackConfig.ZONE_FLASH_GAP_SECONDS
		and not GuiService.ReducedMotionEnabled
	then
		zoneFlash.BackgroundColor3 = color
		zoneFlashSeconds = 0
	end
	drawZoneName()
end

-- Toglie dalla mappa un avversario uscito.
function UIController.removeOpponent(userId: number)
	local marker = opponentMarkers[userId]
	if marker then
		marker:Destroy()
		opponentMarkers[userId] = nil
	end
end

-- Mette sulla mappa il viso di ogni avversario.
function UIController.setOpponents(userIds: { number })
	for userId in table.clone(opponentMarkers) do
		UIController.removeOpponent(userId)
	end
	for index, userId in userIds do
		local color = OPPONENT_COLORS[(index - 1) % #OPPONENT_COLORS + 1]
		local marker = Instance.new("ImageLabel")
		marker.Name = "Opponent"
		marker.ZIndex = 3
		marker.AnchorPoint = Vector2.new(0.5, 0.5)
		marker.Position = UDim2.fromScale(
			OPPONENT_OFFSETS[(index - 1) % #OPPONENT_OFFSETS + 1],
			getMapBarPosition(0).Y.Scale
		)
		marker.Size = UDim2.fromScale(1, 1)
		marker.SizeConstraint = Enum.SizeConstraint.RelativeXX
		marker.BackgroundColor3 = color
		marker.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=48&h=48`
		marker.Parent = mapBar
		UIElements.addCorner(marker, 0.5)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = color
		stroke.Parent = marker
		opponentMarkers[userId] = marker
	end
end

-- Il colore di un giocatore sulla mappa: bianco per chi guarda.
function UIController.getRacerColor(userId: number): Color3
	local marker = opponentMarkers[userId]
	return if marker then marker.BackgroundColor3 else TEXT_COLOR
end

function UIController.setOpponentDistance(userId: number, distance: number)
	local marker = opponentMarkers[userId]
	if marker then
		marker.Position =
			UDim2.fromScale(marker.Position.X.Scale, getMapBarPosition(distance).Y.Scale)
	end
end

-- Il record sulla mappa, in metri; con 0 non c'è ancora.
function UIController.setRecord(distance: number)
	mapRecordMarker.Visible = distance > 0
	mapRecordMarker.Position = getMapBarPosition(distance)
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
	revGauge.Visible = false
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
	local color = getRarityColor(rarity)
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

-- Il numero della marcia rimbalza appena si clicca.
function UIController.playShift()
	gearSeconds = 0
end

-- Va chiamata a ogni fotogramma della corsa.
function UIController.updateBounces(frameSeconds: number)
	raritySeconds += frameSeconds
	gearSeconds += frameSeconds
	recordSeconds += frameSeconds
	zoneNameSeconds += frameSeconds
	zoneFlashSeconds += frameSeconds
	finishSeconds += frameSeconds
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
	gearScale.Scale = FeedbackMath.getBounceScale(gearSeconds, false)
	if countFrom then
		drawRarity(countFrom)
	end
end

-- Il numero che gira al momento fortuna: solo al centro, perché non è ancora quello vero.
function UIController.showSpinningRarity(rarity: number)
	isRarityCentered = false
	messageScale.Scale = 1
	setMessageLift(0)
	messageLabel.Text = Texts.formatRarity(rarity)
	messageLabel.TextColor3 = getRarityColor(rarity)
end

-- Rarità definitiva e nome dell'evento, se c'è.
function UIController.showLuck(luckResult: Types.LuckResult)
	-- Il numero che girava è già arrivato qui: rimbalza senza ricontare.
	startCount(luckResult.rarity, luckResult.rarity)
	eventLabel.Text = Texts.EVENT_NAMES[luckResult.eventId] or ""
	eventLabel.TextColor3 = getRarityColor(luckResult.rarity)
end

-- Numero della marcia e sua zona verde, da 0 a 1 del contagiri; nil se non si cambia più.
function UIController.setGear(gear: number, zoneStart: number?, zoneEnd: number?)
	gearLabel.Text = tostring(gear)
	greenZone.Visible = zoneStart ~= nil
	if zoneStart and zoneEnd then
		greenZone.Position = UDim2.fromScale(zoneStart, 0)
		greenZone.Size = UDim2.fromScale(zoneEnd - zoneStart, 1)
	end
end

-- revs va da 0 a 1; a 1 la lancetta trema e la barra diventa rossa.
function UIController.setRevs(revs: number)
	local isOnLimiter = revs >= 1
	local shake = if isOnLimiter then math.random() * LIMITER_SHAKE else 0
	revNeedle.Position = UDim2.fromScale(revs - shake, 0.5)
	revGauge.BackgroundColor3 = if isOnLimiter then FAILED_COLOR else GAUGE_COLOR
end

-- La rarità della partenza si mostra a parte, quando la comunica il server.
function UIController.showStartResult(startResult: Types.StartResult)
	chargeBar.Visible = not startResult.hasStarted
	revGauge.Visible = startResult.hasStarted
	if not startResult.hasStarted then
		messageLabel.Text = if startResult.isBurned then Texts.BURNED_START else Texts.MISSED_START
		messageLabel.TextColor3 = FAILED_COLOR
	end
end

-- Riporta tutto com'era prima della partenza.
function UIController.showRace()
	resultView.Visible = false
	lobbyView.Visible = false
	raceView.Visible = true
	revGauge.Visible = false
	countFrom = nil
	raritySeconds = math.huge
	gearSeconds = math.huge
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
	eventLabel.Text = ""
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
	resultSouvenirTile.frame.Visible = souvenir ~= nil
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
	resultRarityLabel.Text = if rarity then Texts.formatRarity(rarity) else ""
	resultRarityLabel.TextColor3 = if rarity then getRarityColor(rarity) else TEXT_COLOR
	resultEventLabel.Text = if eventId then Texts.EVENT_NAMES[eventId] or "" else ""
	resultEventLabel.TextColor3 = resultRarityLabel.TextColor3
	resultCoinsLabel.Text = if reward
		then `+{Texts.formatCoins(RewardConfig.getTotalCoins(reward))}`
		else ""
	resultDetailLabel.Text = if reward then Texts.formatRewardDetail(reward) else ""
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
			UDim2.fromScale(1, STANDING_HEIGHT)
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
	lobbyMessageLabel.Text = ""
	lobbyView.Visible = true
end

function UIController.showLobbyMessage(text: string)
	lobbyMessageLabel.Text = text
	lobbyMessageCount += 1
	local messageNumber = lobbyMessageCount
	task.delay(LOBBY_MESSAGE_SECONDS, function()
		-- Se intanto ne è arrivato un altro, a cancellarlo ci pensa il suo.
		if messageNumber == lobbyMessageCount then
			lobbyMessageLabel.Text = ""
		end
	end)
end

function UIController.setReplayHandler(onReplay: () -> ())
	replayHandler = onReplay
end

function UIController.setLobbyHandler(onLobby: () -> ())
	lobbyHandler = onLobby
end

function UIController.setLeaveQueueHandler(onLeaveQueue: () -> ())
	leaveQueueHandler = onLeaveQueue
end

function UIController.setAlbumHandler(onAlbum: () -> ())
	albumHandler = onAlbum
end

function UIController.setMapHandler(onMap: () -> ())
	mapHandler = onMap
end

-- Aprendo una di queste schermate si chiudono le altre.
function UIController.addExclusivePanel(panel: Frame)
	table.insert(exclusivePanels, panel)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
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
	zoneLabel =
		createLabel(raceView, "Zone", UDim2.fromScale(0.5, 0.175), UDim2.fromScale(0.5, 0.05))
	timeLabel =
		createLabel(raceView, "Time", UDim2.fromScale(0.9, 0.03), UDim2.fromScale(0.16, 0.08))
	rarityLabel =
		createLabel(raceView, "Rarity", UDim2.fromScale(0.85, 0.12), UDim2.fromScale(0.28, 0.06))
	messageLabel = createLabel(
		raceView,
		"Message",
		UDim2.fromScale(0.5, MESSAGE_TOP),
		UDim2.fromScale(0.8, 0.12)
	)
	eventLabel =
		createLabel(raceView, "Event", UDim2.fromScale(0.5, 0.485), UDim2.fromScale(0.8, 0.1))
	recordLabel =
		createLabel(raceView, "Record", UDim2.fromScale(0.5, 0.59), UDim2.fromScale(0.7, 0.1))
	recordLabel.Text = Texts.NEW_RECORD
	recordLabel.TextColor3 = RECORD_COLOR
	recordLabel.Visible = false
	recordScale = createScale(recordLabel)
	createMapBar(raceView)
	messageScale = createScale(messageLabel)
	rarityScale = createScale(rarityLabel)
	createTrafficLight(raceView)
	createChargeBar(raceView)
	createRevGauge(raceView)
	createWatchChoice(raceView)
	gearScale = createScale(gearLabel)
	createResultView(screen)
	createLobbyView(screen)
	coinsLabel =
		createLabel(screen, "Coins", UDim2.fromScale(0.12, 0.03), UDim2.fromScale(0.2, 0.07))
	coinsLabel.TextColor3 = COINS_COLOR
	coinsLabel.Text = Texts.DATA_LOADING
	Remotes.DataUpdate.OnClientEvent:Connect(onDataUpdate)

	screen.Parent = playerGui
end

return UIController

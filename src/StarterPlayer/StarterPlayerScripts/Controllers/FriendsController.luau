--!strict
-- La gara tra amici in lobby: il pannello per scegliere chi invitare, aperto dal pulsante AMICI, e la
-- striscia in alto a destra, che c'è solo se si è invitati o già dentro. Le richieste le manda
-- RaceController.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FriendRaceRules = require(ReplicatedStorage.Shared.FriendRaceRules)
local Texts = require(ReplicatedStorage.Shared.Texts)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)

local COLORS = UIElements.COLORS
local ROW_HEIGHT = 0.18
-- Dove stanno i pulsanti della striscia: se ce n'è uno solo occupa il posto a destra.
local RIGHT_BUTTON_X = 0.75
local LEFT_BUTTON_X = 0.25

type Handlers = {
	join: () -> (),
	start: () -> (),
	leave: () -> (),
	sendInvites: (players: { Player }) -> (),
}

local panel: Frame? = nil
local list: ScrollingFrame
local sendButton: TextButton
local strip: Frame
local stripLabel: TextLabel
local joinButton: TextButton
local startButton: TextButton
local leaveButton: TextButton
local handlers: Handlers? = nil
-- Chi è nella gara aperta per noi; nil se non ce n'è una.
local raceNames: { string }? = nil
local isInRace = false
local isRaceHost = false
-- Chi è scelto nel pannello.
local picked: { [Player]: boolean } = {}

local FriendsController = {}

local function addMessageRow(text: string)
	local label = UIElements.createLabel(
		list,
		"Message",
		UDim2.fromScale(0.5, 0),
		UDim2.fromScale(1, ROW_HEIGHT),
		"Body"
	)
	label.Text = text
end

local function addPlayerRow(player: Player)
	local row = UIElements.createButton(
		list,
		player.Name,
		UDim2.fromScale(0.5, 0),
		UDim2.fromScale(1, ROW_HEIGHT),
		COLORS.Friends,
		player.DisplayName,
		"Fill",
		"Body"
	)
	local function draw()
		row.BackgroundColor3 = if picked[player] then COLORS.Friends else COLORS.Row
		row.TextColor3 = if picked[player] then COLORS.Line else COLORS.Text
	end
	draw()
	row.Activated:Connect(function()
		picked[player] = if picked[player] then nil else true
		draw()
	end)
end

-- Chi si può invitare; se c'è già una gara, chi ne fa parte.
local function drawList()
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	sendButton.Visible = false
	if raceNames then
		for _, name in raceNames do
			addMessageRow(name)
		end
		return
	end
	local others = 0
	for _, player in Players:GetPlayers() do
		if player ~= Players.LocalPlayer then
			others += 1
			addPlayerRow(player)
		end
	end
	sendButton.Visible = others > 0
	if others == 0 then
		addMessageRow(Texts.PRIVATE_NOBODY)
	end
end

local function drawStrip()
	local names = raceNames
	strip.Visible = names ~= nil
	UIController.setMenuBadge("Friends", names ~= nil and not isInRace)
	if not names then
		return
	end
	stripLabel.Text = Texts.formatPrivateRace(names, isInRace)
	joinButton.Visible = not isInRace
	leaveButton.Visible = isInRace
	startButton.Visible = isRaceHost and #names >= FriendRaceRules.MIN_RACERS
end

local function sendInvites()
	local chosen: { Player } = {}
	for player in picked do
		if player.Parent == Players then
			table.insert(chosen, player)
		end
	end
	if #chosen < 1 or #chosen > FriendRaceRules.MAX_INVITES then
		UIController.showLobbyMessage(Texts.PRIVATE_PICK)
		return
	end
	if panel then
		panel.Visible = false
	end
	if handlers then
		handlers.sendInvites(chosen)
	end
end

-- La gara tra amici che ci riguarda. names nil: non ce n'è una, si può invitare.
function FriendsController.setRace(names: { string }?, isMember: boolean, isHost: boolean)
	raceNames = names
	isInRace = isMember
	isRaceHost = isHost
	if panel then
		drawStrip()
		if panel.Visible then
			drawList()
		end
	end
end

function FriendsController.setHandlers(
	onJoin: () -> (),
	onStart: () -> (),
	onLeave: () -> (),
	onSendInvites: (players: { Player }) -> ()
)
	handlers = { join = onJoin, start = onStart, leave = onLeave, sendInvites = onSendInvites }
end

local function createPanel(parent: Frame)
	local newPanel, titleLabel =
		UIElements.createSidePanel(parent, "FriendsPanel", 0.36, COLORS.Friends)
	titleLabel.Text = Texts.PRIVATE_INVITE
	list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.fromScale(0.5, 0.15)
	list.Size = UDim2.fromScale(0.92, 0.65)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = COLORS.Friends
	list.Parent = newPanel
	-- I bordi spessi delle righe uscirebbero dall'elenco e verrebbero tagliati.
	local margin = Instance.new("UIPadding")
	margin.PaddingLeft = UDim.new(0.03, 0)
	margin.PaddingRight = UDim.new(0.05, 0)
	margin.PaddingTop = UDim.new(0, 8)
	margin.PaddingBottom = UDim.new(0, 8)
	margin.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 12)
	layout.Parent = list

	sendButton = UIElements.createButton(
		newPanel,
		"Send",
		UDim2.fromScale(0.5, 0.84),
		UDim2.fromScale(0.86, 0.12),
		COLORS.Friends,
		Texts.PRIVATE_SEND_INVITES,
		"Fill",
		"Title"
	)
	sendButton.Activated:Connect(sendInvites)
	panel = newPanel

	local function toggle()
		newPanel.Visible = not newPanel.Visible
	end
	newPanel:GetPropertyChangedSignal("Visible"):Connect(function()
		if newPanel.Visible then
			table.clear(picked)
			drawList()
			-- Con il controller un pulsante si preme solo se è selezionato.
			if UserInputService:GetLastInputType().Name:match("^Gamepad") then
				GuiService.SelectedObject = list:FindFirstChildWhichIsA("TextButton")
			end
		end
	end)
	UIController.addExclusivePanel(newPanel, "Friends")
	UIController.setMenuHandler("Friends", toggle)
end

local function createStripButton(name: string, x: number, color: Color3, text: string): TextButton
	return UIElements.createButton(
		strip,
		name,
		UDim2.fromScale(x, 0.59),
		UDim2.fromScale(0.42, 0.34),
		color,
		text,
		if color == COLORS.Danger then "Outline" else "Fill",
		"Body"
	)
end

-- Sotto la striscia della coda.
local function createStrip(parent: Frame)
	strip = UIElements.createPanel(
		parent,
		"FriendRace",
		Vector2.new(1, 0),
		UDim2.fromScale(0.988, 0.135),
		UDim2.fromScale(0.32, 0.2),
		COLORS.Friends
	)
	stripLabel = UIElements.createLabel(
		strip,
		"Text",
		UDim2.fromScale(0.5, 0.05),
		UDim2.fromScale(0.94, 0.46),
		"Note"
	)
	joinButton = createStripButton("Join", RIGHT_BUTTON_X, COLORS.Go, Texts.PRIVATE_JOIN)
	leaveButton = createStripButton("Leave", RIGHT_BUTTON_X, COLORS.Danger, Texts.LEAVE_QUEUE)
	startButton = createStripButton("Start", LEFT_BUTTON_X, COLORS.Go, Texts.PRIVATE_START)
	joinButton.Activated:Connect(function()
		if handlers then
			handlers.join()
		end
	end)
	leaveButton.Activated:Connect(function()
		if handlers then
			handlers.leave()
		end
	end)
	startButton.Activated:Connect(function()
		if handlers then
			handlers.start()
		end
	end)
end

function FriendsController.start()
	local lobbyView = UIController.getLobbyView()
	createStrip(lobbyView)
	createPanel(lobbyView)
	-- Una gara può essere arrivata prima che esistesse la striscia.
	drawStrip()
	lobbyView:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel then
			panel.Visible = false
		end
	end)
	local function onPlayersChanged(player: Player)
		if panel and panel.Visible and player ~= Players.LocalPlayer then
			drawList()
		end
	end
	Players.PlayerAdded:Connect(onPlayersChanged)
	Players.PlayerRemoving:Connect(function(player: Player)
		picked[player] = nil
		-- Durante l'evento il giocatore è ancora nell'elenco.
		task.defer(onPlayersChanged, player)
	end)
end

return FriendsController

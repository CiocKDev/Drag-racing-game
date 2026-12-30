--!strict
-- A sinistra durante la corsa: tre barre che si riempiono una dopo l'altra lungo la zona, del suo colore.
-- Al portale si svuotano e ripartono con il colore nuovo. Mostrano anche avversari e record.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)
local ZoneProgress = require(ReplicatedStorage.Shared.ZoneProgress)

local COLORS = UIElements.COLORS
-- Dove stanno i visi degli avversari, in larghezze della colonna: ai lati, perché chi è vicino in
-- classifica finirebbe sotto il segno del giocatore.
local OPPONENT_OFFSETS = { -0.35, 1.35, -1.2, 2.2 }
local OPPONENT_COLORS = {
	Color3.fromRGB(255, 75, 70),
	Color3.fromRGB(70, 160, 255),
	Color3.fromRGB(70, 225, 95),
	Color3.fromRGB(255, 140, 40),
}

type Opponent = { marker: ImageLabel, distance: number }

local column: Frame
local fills: { Frame } = {}
local playerMarker: Frame
local recordMarker: Frame
local columnScale: UIScale
local opponents: { [number]: Opponent } = {}
local recordDistance = 0
local shownZoneIndex = 0
-- Secondi dall'ultimo cambio di zona: la colonna rimbalza.
local changeSeconds = math.huge

local ZoneBars = {}

local function drawOpponent(opponent: Opponent)
	local marker = opponent.marker
	marker.Position = UDim2.fromScale(
		marker.Position.X.Scale,
		1 - ZoneProgress.getMarkerPosition(opponent.distance, shownZoneIndex)
	)
end

-- Il record si vede solo nella zona in cui è stato fatto.
local function drawRecord()
	local zoneIndex, progress = ZoneProgress.get(recordDistance)
	recordMarker.Visible = recordDistance > 0 and zoneIndex == shownZoneIndex
	recordMarker.Position = UDim2.fromScale(0.5, 1 - ZoneProgress.getPosition(progress))
end

function ZoneBars.setDistance(distance: number)
	local zoneIndex, progress = ZoneProgress.get(distance)
	if zoneIndex ~= shownZoneIndex then
		if zoneIndex > shownZoneIndex and shownZoneIndex > 0 then
			changeSeconds = 0
		end
		shownZoneIndex = zoneIndex
		local color = Color3.fromHex(ZoneConfig.ZONES[zoneIndex].colorHex)
		for _, fill in fills do
			fill.BackgroundColor3 = color
		end
		drawRecord()
		for _, opponent in opponents do
			drawOpponent(opponent)
		end
	end
	for index, fill in fills do
		local share = ZoneProgress.getFill(progress, index)
		fill.Visible = share > 0
		fill.Size = UDim2.fromScale(1, share)
	end
	playerMarker.Position = UDim2.fromScale(0.5, 1 - ZoneProgress.getPosition(progress))
end

-- In metri; con 0 non c'è ancora.
function ZoneBars.setRecord(distance: number)
	recordDistance = distance
	drawRecord()
end

function ZoneBars.removeOpponent(userId: number)
	local opponent = opponents[userId]
	if opponent then
		opponent.marker:Destroy()
		opponents[userId] = nil
	end
end

-- Mette sulle barre il viso di ogni avversario.
function ZoneBars.setOpponents(userIds: { number })
	for userId in table.clone(opponents) do
		ZoneBars.removeOpponent(userId)
	end
	for index, userId in userIds do
		local color = OPPONENT_COLORS[(index - 1) % #OPPONENT_COLORS + 1]
		local marker = Instance.new("ImageLabel")
		marker.Name = "Opponent"
		marker.ZIndex = 3
		marker.AnchorPoint = Vector2.new(0.5, 0.5)
		marker.Position = UDim2.fromScale(OPPONENT_OFFSETS[(index - 1) % #OPPONENT_OFFSETS + 1], 1)
		marker.Size = UDim2.fromScale(0.85, 0.85)
		marker.SizeConstraint = Enum.SizeConstraint.RelativeXX
		marker.BackgroundColor3 = color
		marker.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=48&h=48`
		marker.Parent = column
		UIElements.addCorner(marker, 0.5)
		UIElements.addBorder(marker, color)
		opponents[userId] = { marker = marker, distance = 0 }
		drawOpponent(opponents[userId])
	end
end

function ZoneBars.setOpponentDistance(userId: number, distance: number)
	local opponent = opponents[userId]
	if opponent then
		opponent.distance = distance
		drawOpponent(opponent)
	end
end

-- Va chiamata a ogni fotogramma della corsa.
function ZoneBars.update(frameSeconds: number)
	changeSeconds += frameSeconds
	columnScale.Scale = 1 + (FeedbackMath.getBounceScale(changeSeconds, false) - 1) / 3
end

-- Prima di una nuova corsa.
function ZoneBars.reset()
	shownZoneIndex = 0
	changeSeconds = math.huge
	ZoneBars.setDistance(0)
	ZoneBars.update(0)
end

function ZoneBars.create(parent: Instance)
	column = Instance.new("Frame")
	column.Name = "ZoneBars"
	column.AnchorPoint = Vector2.new(0.5, 0.5)
	column.Position = UDim2.fromScale(0.046, 0.54)
	column.Size = UDim2.fromScale(0.022, 0.74)
	column.BackgroundTransparency = 1
	column.Parent = parent
	columnScale = UIElements.addScale(column)

	for index = 1, ZoneProgress.BAR_COUNT do
		local bar = Instance.new("Frame")
		bar.Name = `Bar{index}`
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.fromScale(0, 1 - ZoneProgress.getBarStart(index))
		bar.Size = UDim2.fromScale(1, ZoneProgress.BAR_SIZE)
		bar.BackgroundColor3 = COLORS.Base
		bar.BorderSizePixel = 0
		bar.Parent = column
		UIElements.addCorner(bar, 0.35)
		UIElements.addBorder(bar, COLORS.Line)

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.AnchorPoint = Vector2.new(0, 1)
		fill.Position = UDim2.fromScale(0, 1)
		fill.BorderSizePixel = 0
		fill.Parent = bar
		UIElements.addCorner(fill, 0.35)
		fills[index] = fill
	end

	recordMarker = Instance.new("Frame")
	recordMarker.Name = "Record"
	recordMarker.ZIndex = 2
	recordMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	recordMarker.Size = UDim2.fromScale(1.7, 0.012)
	recordMarker.BackgroundColor3 = COLORS.Coins
	recordMarker.BorderSizePixel = 0
	recordMarker.Visible = false
	recordMarker.Parent = column
	UIElements.addCorner(recordMarker, 0.5)
	UIElements.addBorder(recordMarker, COLORS.Line)
	local label = UIElements.createLabel(
		recordMarker,
		"Label",
		UDim2.fromScale(1.12, 0.5),
		UDim2.fromScale(2.2, 4),
		"Note"
	)
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = COLORS.Coins
	label.Text = Texts.RECORD

	playerMarker = Instance.new("Frame")
	playerMarker.Name = "Player"
	-- Sopra gli avversari.
	playerMarker.ZIndex = 4
	playerMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	playerMarker.Size = UDim2.fromScale(1.35, 1.35)
	playerMarker.SizeConstraint = Enum.SizeConstraint.RelativeXX
	playerMarker.BackgroundColor3 = COLORS.Text
	playerMarker.Parent = column
	UIElements.addCorner(playerMarker, 0.5)
	UIElements.addBorder(playerMarker, COLORS.Line)
	ZoneBars.reset()
end

return ZoneBars

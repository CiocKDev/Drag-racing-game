--!strict
-- La casella di un souvenir, uguale a fine corsa e nell'Album: il colore dello sfondo dice la versione.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)

local MISSING_COLOR = Color3.fromRGB(75, 75, 105)
-- Le icone sono emoji, che ignorano TextColor3 e GroupColor3: a farne sagome è un gradiente nero.
local SILHOUETTE = ColorSequence.new(Color3.fromRGB(0, 0, 0))
local VERSION_COLORS: { [string]: Color3 } = {
	Normal = Color3.fromRGB(150, 175, 225),
	Gold = Color3.fromRGB(255, 200, 40),
	Rainbow = Color3.fromRGB(255, 255, 255),
}
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 95, 95)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 215, 70)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 110)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 105, 255)),
})

export type Tile = {
	frame: Frame,
	icon: TextLabel,
	rainbow: UIGradient,
	silhouette: UIGradient,
}

local SouvenirTile = {}

-- La posizione è il centro in alto. La casella è il quadrato più grande che sta in size.
function SouvenirTile.create(parent: Instance, name: string, position: UDim2, size: UDim2): Tile
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	UIElements.addCorner(frame, 0.15)

	local constraint = Instance.new("UIAspectRatioConstraint")
	constraint.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Parent = frame

	local rainbow = Instance.new("UIGradient")
	rainbow.Color = RAINBOW
	rainbow.Rotation = 45
	rainbow.Parent = frame

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.8, 0.8)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	-- Senza, le emoji si fermano a 100 punti e sugli schermi grandi restano piccole.
	icon.RichText = true
	icon.Parent = frame

	local silhouette = Instance.new("UIGradient")
	silhouette.Color = SILHOUETTE
	silhouette.Parent = icon
	return { frame = frame, icon = icon, rainbow = rainbow, silhouette = silhouette }
end

-- version è nil se il souvenir manca: se ne vede solo la sagoma.
function SouvenirTile.show(tile: Tile, icon: string, version: Types.SouvenirVersion?)
	tile.icon.Text = icon
	tile.silhouette.Enabled = version == nil
	tile.frame.BackgroundColor3 = if version then VERSION_COLORS[version] else MISSING_COLOR
	tile.rainbow.Enabled = version == "Rainbow"
end

return SouvenirTile

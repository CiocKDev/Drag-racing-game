--!strict
-- Tutte le auto del gioco, dalla più debole alla più forte. Per aggiungerne una basta una voce qui, con
-- il suo nome in Texts.CAR_NAMES, e un modello in Assets/Cars che si chiama come il suo id. Finché il
-- modello non c'è, l'auto è fatta di blocchi (blocks).

local CarMotion = require("./CarMotion")
local RaceConfig = require("./RaceConfig")
local Types = require("./Types")

local KMH_PER_METER_PER_SECOND = 3.6

-- Per ora uguali per tutte: le auto si distinguono dal potenziale, non dal ritmo dei click.
local GEAR_SECONDS = { 2, 2.35, 2.7, 3, 3.35 } -- provvisorio

local CAR_SPECS: { Types.CarSpec } = {
	{
		id = "Rusty",
		price = 0, -- la prima è gratuita
		baseSpeedKmh = 8, -- provvisorio
		startSpeedKmh = 44, -- provvisorio
		shiftSpeedKmh = 28, -- provvisorio
		tier = 1,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#B5653A", -- provvisorio
		trailHex = "#FF8A3D", -- provvisorio
		-- Un catorcio: vibra già da fermo, traballa in marcia e parte a balzelli. provvisorio
		motion = {
			idleShare = 0.35,
			hopStuds = 0.22,
			hopsPerSecond = 7,
			swayDegrees = 1.6,
			launchDegrees = 9,
			launchHops = 3,
			launchSeconds = 1.1,
		},
		enginePitch = 0.88, -- provvisorio
		engineSputter = 0.1, -- provvisorio
		-- provvisorio
		blocks = {
			accentHex = "#8C8C8C",
			width = 6,
			height = 2,
			length = 12,
			cabinHeight = 1.8,
			cabinLength = 5.5,
			cabinOffset = 1,
			wheelDiameter = 2.4,
			spoilerHeight = 1.2,
		},
	},
	{
		id = "Bubble",
		price = 5000, -- provvisorio
		baseSpeedKmh = 20, -- provvisorio
		startSpeedKmh = 50, -- provvisorio
		shiftSpeedKmh = 34, -- provvisorio
		tier = 1,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#FF8AC4", -- provvisorio
		trailHex = "#FF8AC4", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#FFFFFF",
			width = 6.4,
			height = 3,
			length = 9.5,
			cabinHeight = 2.6,
			cabinLength = 6.5,
			cabinOffset = 0,
			wheelDiameter = 2.2,
			spoilerHeight = 0,
		},
	},
	{
		id = "Bassline",
		price = 9000, -- provvisorio
		baseSpeedKmh = 35, -- provvisorio
		startSpeedKmh = 58, -- provvisorio
		shiftSpeedKmh = 39, -- provvisorio
		tier = 1,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#3E4A8C", -- provvisorio
		trailHex = "#FFB020", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#FFB020",
			width = 6.4,
			height = 2.2,
			length = 14,
			cabinHeight = 2,
			cabinLength = 7,
			cabinOffset = 0.5,
			wheelDiameter = 2.4,
			spoilerHeight = 0,
		},
	},
	{
		id = "Zigzag",
		price = 16000, -- provvisorio
		baseSpeedKmh = 55, -- provvisorio
		startSpeedKmh = 68, -- provvisorio
		shiftSpeedKmh = 45, -- provvisorio
		tier = 2,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#FFD21F", -- provvisorio
		trailHex = "#FFF04A", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#222222",
			width = 6.4,
			height = 1.7,
			length = 13,
			cabinHeight = 1.5,
			cabinLength = 5,
			cabinOffset = 1.5,
			wheelDiameter = 2.5,
			spoilerHeight = 1.4,
		},
	},
	{
		id = "NeonKitsune",
		price = 27000, -- provvisorio
		baseSpeedKmh = 80, -- provvisorio
		startSpeedKmh = 80, -- provvisorio
		shiftSpeedKmh = 52, -- provvisorio
		tier = 2,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#8A2BE2", -- provvisorio
		trailHex = "#B14BFF", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#28F0FF",
			width = 6.6,
			height = 1.5,
			length = 13.5,
			cabinHeight = 1.3,
			cabinLength = 5,
			cabinOffset = 1.2,
			wheelDiameter = 2.5,
			spoilerHeight = 2,
		},
	},
	{
		id = "Frostbite",
		price = 46000, -- provvisorio
		baseSpeedKmh = 110, -- provvisorio
		startSpeedKmh = 96, -- provvisorio
		shiftSpeedKmh = 62, -- provvisorio
		tier = 2,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#A8E6FF", -- provvisorio
		trailHex = "#CFF4FF", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#FFFFFF",
			width = 6.8,
			height = 1.8,
			length = 13,
			cabinHeight = 1.6,
			cabinLength = 4.5,
			cabinOffset = 2,
			wheelDiameter = 2.7,
			spoilerHeight = 1,
		},
	},
	{
		id = "Hothead",
		price = 80000, -- provvisorio
		baseSpeedKmh = 150, -- provvisorio
		startSpeedKmh = 114, -- provvisorio
		shiftSpeedKmh = 72, -- provvisorio
		tier = 3,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#D8301F", -- provvisorio
		trailHex = "#FF3B1F", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#FF9A1F",
			width = 7,
			height = 2.4,
			length = 14.5,
			cabinHeight = 1.4,
			cabinLength = 4.5,
			cabinOffset = 3,
			wheelDiameter = 3,
			spoilerHeight = 0.8,
		},
	},
	{
		id = "SugarRush",
		price = 140000, -- provvisorio
		baseSpeedKmh = 195, -- provvisorio
		startSpeedKmh = 138, -- provvisorio
		shiftSpeedKmh = 87, -- provvisorio
		tier = 3,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#FF6FB5", -- provvisorio
		trailHex = "#7DF2C8", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#7DF2C8",
			width = 6.8,
			height = 1.9,
			length = 12.5,
			cabinHeight = 0.8,
			cabinLength = 4,
			cabinOffset = 1.5,
			wheelDiameter = 3.2,
			spoilerHeight = 0,
		},
	},
	{
		id = "RaptorX",
		price = 250000, -- provvisorio
		baseSpeedKmh = 250, -- provvisorio
		startSpeedKmh = 166, -- provvisorio
		shiftSpeedKmh = 104, -- provvisorio
		tier = 3,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#4F8F2F", -- provvisorio
		trailHex = "#7BE04A", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#E8D9A0",
			width = 7.2,
			height = 3,
			length = 13.5,
			cabinHeight = 2.4,
			cabinLength = 6,
			cabinOffset = 1,
			wheelDiameter = 4.2,
			spoilerHeight = 1,
		},
	},
	{
		id = "DeepDrift",
		price = 480000, -- provvisorio
		baseSpeedKmh = 320, -- provvisorio
		startSpeedKmh = 198, -- provvisorio
		shiftSpeedKmh = 122, -- provvisorio
		tier = 4,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#0F6E9C", -- provvisorio
		trailHex = "#1FA8E0", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#4DFFE0",
			width = 7,
			height = 1.6,
			length = 16,
			cabinHeight = 1.4,
			cabinLength = 6,
			cabinOffset = 0,
			wheelDiameter = 2.6,
			spoilerHeight = 3,
		},
	},
	{
		id = "Glitch",
		price = 1000000, -- provvisorio
		baseSpeedKmh = 410, -- provvisorio
		startSpeedKmh = 238, -- provvisorio
		shiftSpeedKmh = 144, -- provvisorio
		tier = 4,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#1A1A1A", -- provvisorio
		trailHex = "#2BFF88", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#39FF14",
			width = 7.4,
			height = 1.3,
			length = 15,
			cabinHeight = 1,
			cabinLength = 5,
			cabinOffset = 1,
			wheelDiameter = 2.8,
			spoilerHeight = 2.4,
		},
	},
	{
		id = "NovaPrime",
		price = 2000000, -- provvisorio
		baseSpeedKmh = 520, -- provvisorio
		startSpeedKmh = 290, -- provvisorio
		shiftSpeedKmh = 174, -- provvisorio
		tier = 4,
		gearSeconds = GEAR_SECONDS,
		colorHex = "#F4F4FF", -- provvisorio
		trailHex = "#FFF6D6", -- provvisorio
		motion = CarMotion.STILL,
		enginePitch = 1,
		engineSputter = 0,
		-- provvisorio
		blocks = {
			accentHex = "#FFC21F",
			width = 5,
			height = 1.8,
			length = 19,
			cabinHeight = 1.4,
			cabinLength = 4,
			cabinOffset = 5,
			wheelDiameter = 3.6,
			spoilerHeight = 3.2,
		},
	},
}

-- Aggiunge il potenziale: i metri fatti alla velocità che si ottiene sommando le tre statistiche, con la
-- partenza e tutti i cambi riusciti.
local function createCar(spec: Types.CarSpec): Types.CarData
	local speedKmh = spec.baseSpeedKmh + spec.startSpeedKmh + spec.shiftSpeedKmh * #spec.gearSeconds
	-- any: alla copia manca ancora il campo potential.
	local car = table.clone(spec) :: any
	car.potential = math.round(speedKmh * RaceConfig.DURATION_SECONDS / KMH_PER_METER_PER_SECOND)
	return car
end

local CAR_LIST: { Types.CarData } = {}
-- La chiave è l'id, uguale al nome del modello in Assets/Cars.
local CARS: { [string]: Types.CarData } = {}
for index, spec in CAR_SPECS do
	local car = createCar(spec)
	CAR_LIST[index] = car
	CARS[car.id] = car
end

local CarConfig = {
	DEFAULT_CAR_ID = "Rusty",
	CAR_LIST = CAR_LIST,
	CARS = CARS,
	createCar = createCar,
}

return CarConfig

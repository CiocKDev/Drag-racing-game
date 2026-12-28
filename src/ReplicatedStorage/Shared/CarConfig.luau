--!strict
-- Tutte le auto del gioco. La chiave è l'id, uguale al nome del modello in Assets/Cars.

local Types = require("./Types")

local CARS: { [string]: Types.CarData } = {
	Rusty = {
		id = "Rusty",
		potential = 600, -- provvisorio
		gearSeconds = { 2.1, 2.4, 2.7, 3 }, -- provvisorio
		colorHex = "#B5653A", -- provvisorio
	},
}

local CarConfig = {
	DEFAULT_CAR_ID = "Rusty",
	CARS = CARS,
}

return CarConfig

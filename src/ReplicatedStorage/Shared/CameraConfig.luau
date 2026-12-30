--!strict
-- Numeri delle inquadrature della corsa (GDD 11.1). Distanze in studs, tempi in secondi.

local Types = require("./Types")

-- Le inquadrature sono rispetto all'asfalto sotto l'auto: X a destra, Z dietro.
local LOW: Types.CameraShot = { x = 5.2, y = 2.4, z = 10, lookX = -2, lookY = 4, lookZ = -26 } -- provvisorio
local CHASE: Types.CameraShot = { x = 0, y = 11, z = 24, lookX = 0, lookY = 2, lookZ = -20 }
-- Da dove si stacca verso la mappa.
local RISE: Types.CameraShot = { x = 0, y = 90, z = 45, lookX = 0, lookY = 0, lookZ = -15 } -- provvisorio
-- Di lato; il segno di X dipende dalla corsia, così la telecamera resta sopra la strada.
local STOP: Types.CameraShot = { x = 26, y = 7, z = 6, lookX = 0, lookY = 3, lookZ = 3 } -- provvisorio

return {
	LOW = LOW,
	CHASE = CHASE,
	RISE = RISE,
	STOP = STOP,

	-- Presentazione: prima il volo sulla mappa, poi il giro attorno alle auto, fino alla prima luce.
	FLIGHT_SECONDS = 1.5, -- provvisorio
	FLIGHT_HEIGHT = 48, -- provvisorio
	ORBIT_RADIUS = 27, -- provvisorio
	ORBIT_HEIGHT = 10, -- provvisorio
	-- Gradi attorno alle auto: 0 è dietro, 180 davanti.
	ORBIT_START_DEGREES = 200, -- provvisorio
	ORBIT_END_DEGREES = 35, -- provvisorio
	LOW_BLEND_SECONDS = 0.5, -- provvisorio
	-- Tremolio al semaforo.
	LOW_SHAKE_STUDS = 0.06, -- provvisorio

	-- Partenza: in quanto tempo la telecamera raggiunge l'auto e quanto resta indietro intanto.
	LAUNCH_SECONDS = 1.4, -- provvisorio
	LAUNCH_LAG_STUDS = 14, -- provvisorio
	-- Gradi in più di campo visivo alla velocità massima.
	RUSH_FIELD_OF_VIEW_DEGREES = 14, -- provvisorio

	-- Zoom breve di metà corsa: parte dopo un cambio e finisce ben prima della zona verde.
	ZOOM_SECONDS = 1.7, -- provvisorio
	ZOOM_MIN_SECONDS = 1, -- provvisorio
	ZOOM_EASE_SECONDS = 0.45, -- provvisorio
	ZOOM_MARGIN_SECONDS = 0.4, -- provvisorio
	-- Sotto i 40 studs non c'è niente sopra la strada: più in alto passerelle e insegne coprono le auto.
	ZOOM_HEIGHT = 36,
	ZOOM_BEHIND_STUDS = 70, -- provvisorio
	-- Auto più lontane di così tra loro si vedono sulla mappa: tornare indietro fino all'ultima sarebbe
	-- uno strappo.
	ZOOM_MAX_SPREAD_STUDS = 900, -- provvisorio

	-- Zoom grande, in secondi prima dello scadere: a cambi finiti, e si torna sull'auto per l'arresto.
	MAP_START_BEFORE_FINISH_SECONDS = 2.6, -- provvisorio
	MAP_END_BEFORE_FINISH_SECONDS = 0.3, -- provvisorio
	MAP_EASE_SECONDS = 0.7, -- provvisorio
	-- Quota dello zoom in cui si sale dalla strada, prima di passare alla mappa.
	MAP_RISE_SHARE = 0.35, -- provvisorio

	-- Se la corsa cambia mentre si è in alto, per esempio con un click in anticipo, si torna giù così.
	ZOOM_RETURN_SECONDS = 0.15, -- provvisorio

	STOP_BLEND_SECONDS = 0.8, -- provvisorio
	-- Quanto si resta di lato dopo che l'auto è ferma: poi si torna dietro, dove si vede la festa.
	STOP_HOLD_SECONDS = 0.6, -- provvisorio

	-- Alza la mappa sullo schermo: in basso ci sono marcia e contagiri.
	MAP_TILT_DEGREES = 5, -- provvisorio

	-- Lunghezza di ogni zona sulla mappa in miniatura.
	MAP_ZONE_STUDS = 50, -- provvisorio
	-- Lunghezza delle strisce di Assets/MapLOD, uguale per tutte le zone.
	MAP_MODEL_STUDS = 1000,
}

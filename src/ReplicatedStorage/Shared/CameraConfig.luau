--!strict
-- Numeri delle inquadrature della corsa (GDD 11.1). Distanze in studs, tempi in secondi.

local Types = require("./Types")

-- Le inquadrature sono rispetto all'asfalto sotto l'auto: X a destra, Z dietro.
local LOW: Types.CameraShot = { x = 5.2, y = 2.4, z = 10, lookX = -2, lookY = 4, lookZ = -26 } -- provvisorio
local CHASE: Types.CameraShot = { x = 0, y = 11, z = 24, lookX = 0, lookY = 2, lookZ = -20 }
-- Di lato; il segno di X dipende dalla corsia, così la telecamera resta sopra la strada.
local STOP: Types.CameraShot = { x = 26, y = 7, z = 6, lookX = 0, lookY = 3, lookZ = 3 } -- provvisorio
-- Momento fortuna: di lato, vicino; poi, per il Mega Nitro, davanti al cofano. X come in STOP.
local CLOSE: Types.CameraShot = { x = 13, y = 5, z = 7, lookX = 0, lookY = 5, lookZ = -1 } -- provvisorio
local HOOD: Types.CameraShot = { x = 9, y = 7.5, z = -13, lookX = 0, lookY = 4.5, lookZ = -2 } -- provvisorio

return {
	CLOSE = CLOSE,
	HOOD = HOOD,
	LOW = LOW,
	CHASE = CHASE,
	STOP = STOP,

	-- Presentazione: il giro attorno alle auto, fino alla prima luce.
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

	-- Eventi molto rari: quanto la telecamera segue l'auto che si alza e si sposta, e quanto la guarda. Meno di
	-- 1: così si vede che si muove.
	POSE_FOLLOW_SHARE = 0.5, -- provvisorio
	POSE_LOOK_SHARE = 0.9, -- provvisorio

	STOP_BLEND_SECONDS = 0.8, -- provvisorio
	-- Quanto si resta di lato dopo che l'auto è ferma: poi si torna dietro, dove si vede la festa.
	STOP_HOLD_SECONDS = 0.6, -- provvisorio

	-- Se un'auto si ferma accanto, tra la telecamera e quella che si guarda, si sale per vederla da sopra.
	STOP_LIFT_STUDS = 10, -- provvisorio
	-- Fin qui, lungo la strada, l'auto accanto copre del tutto; oltre il secondo valore non dà fastidio.
	STOP_BLOCKED_STUDS = 12, -- provvisorio
	STOP_CLEAR_STUDS = 30, -- provvisorio
}

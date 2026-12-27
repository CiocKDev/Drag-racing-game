--!strict
-- Avvia tutti i ModuleScript di una cartella (Services o Controllers).
-- Prima chiama init() su tutti, uno alla volta e in ordine alfabetico, poi start() su tutti.
-- Un errore in require o init blocca l'avvio: meglio saperlo subito che giocare a metà.

type Startable = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local Loader = {}

function Loader.run(folder: Instance)
	local scripts: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(scripts, child)
		end
	end
	table.sort(scripts, function(a: ModuleScript, b: ModuleScript): boolean
		return a.Name < b.Name
	end)

	local modules: { Startable } = {}
	for _, moduleScript in scripts do
		table.insert(modules, (require :: any)(moduleScript) :: Startable)
	end

	for _, module in modules do
		if module.init then
			module.init()
		end
	end
	for _, module in modules do
		if module.start then
			task.spawn(module.start)
		end
	end
end

return Loader

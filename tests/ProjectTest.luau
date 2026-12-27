-- Controlla le regole di AGENTS.md che si possono verificare da sole.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local REMOTES_FOLDER = "src/ReplicatedStorage/Remotes"

local function forEachLuauFile(folder: string, visit: (path: string) -> ())
	for _, name in fs.readDir(folder) do
		local path = `{folder}/{name}`
		if fs.isDir(path) then
			-- Le librerie esterne restano come le ha scritte l'autore.
			if name ~= "Vendor" then
				forEachLuauFile(path, visit)
			end
		elseif string.match(name, "%.luau$") then
			visit(path)
		end
	end
end

return {
	["ogni script inizia con --!strict"] = function()
		forEachLuauFile("src", function(path)
			local source = fs.readFile(path)
			assert(string.sub(source, 1, 9) == "--!strict", `{path} non inizia con --!strict`)
		end)
	end,

	["si usa .luau e non .lua"] = function()
		local function visit(folder: string)
			for _, name in fs.readDir(folder) do
				local path = `{folder}/{name}`
				if fs.isDir(path) then
					visit(path)
				else
					assert(not string.match(name, "%.lua$"), `{path} deve finire in .luau`)
				end
			end
		end
		visit("src")
	end,

	["ogni remote è un RemoteEvent o una RemoteFunction"] = function()
		for _, name in fs.readDir(REMOTES_FOLDER) do
			local model = serde.decode("json", fs.readFile(`{REMOTES_FOLDER}/{name}`))
			assert(
				model.className == "RemoteEvent" or model.className == "RemoteFunction",
				`{name} ha className {model.className}`
			)
		end
	end,
}

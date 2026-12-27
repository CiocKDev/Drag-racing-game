-- Esegue i test fuori da Roblox: lune run tests/run
-- Ogni file tests/<Modulo>Test.luau restituisce una tabella { ["cosa verifica"] = funzione }.

local fs = require("@lune/fs")
local process = require("@lune/process")

local passed, failed = 0, 0

for _, fileName in fs.readDir("tests") do
	local testName = string.match(fileName, "^(%w+Test)%.luau$")
	if testName then
		local cases = require("./" .. testName)
		for caseName, run in cases do
			local ok, message = pcall(run)
			if ok then
				passed += 1
			else
				failed += 1
				print(`FALLITO  {testName}: {caseName}\n         {message}`)
			end
		end
	end
end

print(`Test: {passed} riusciti, {failed} falliti`)
if passed + failed == 0 or failed > 0 then
	process.exit(1)
end

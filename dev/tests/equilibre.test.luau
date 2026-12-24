--[[
	Équilibre des trois robots et des canons : des duels entre deux robots IA du même niveau, qui ne diffèrent que par une pièce. Vrai serveur.
	  lune run dev/tests/equilibre.test.luau <emplacement> <pièce A> <pièce B> [duels] [niveau]
	  ex. : lune run dev/tests/equilibre.test.luau Chassis Scorpion Crabe 20 3
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local cle, a, b = process.args[1] or "Chassis", process.args[2] or "Arachnide", process.args[3] or "Scorpion"
local duels, niveau = tonumber(process.args[4]) or 12, tonumber(process.args[5]) or 3
serveur.garder("Arene")
serveur.lancer()
local S = "src/server/Services/"
local Modifs = serveur.charger("src/shared/Robots/Modifs.luau")
local IAService, CombatService = serveur.charger(S .. "IAService.luau"), serveur.charger(S .. "CombatService.luau")
local carte = serveur.charger("src/shared/Cartes/Liste.luau").Cartes.Arene
serveur.charger(S .. "CarteService.luau").presents = function()
	return 1 -- sans joueur dans l'arène, les robots IA sont retirés
end
serveur.avancer(0.5)

local choix = a
Modifs.hasard = function()
	local e = table.clone(Modifs.Defaut)
	assert(e[cle], `{cle} n'existe pas`)
	e[cle] = choix
	return e
end
local uses = {}
serveur.annonce = function(nom, _, etape, d)
	if nom == "CapaciteVue" then
		local quoi = `{d.Genre} {etape}`
		uses[quoi] = (uses[quoi] or 0) + 1
	end
end
local gagne, nuls, temps = { 0, 0 }, 0, 0
for i = 1, duels do
	local finis = { false, false }
	local robots = {}
	for n = 1, 2 do
		choix = if n == 1 then a else b
		local x = if (i + n) % 2 == 0 then 22 else -22 -- chacun son tour de chaque côté
		robots[n] = IAService.creer(carte, niveau, {
			Nom = `D{n}`, Titre = choix, Equipe = n,
			Depart = CFrame.lookAt(carte.Centre + Vector3.new(x, 0, 24), carte.Centre + Vector3.new(0, 0, 24)),
			Fini = function()
				finis[n] = true
			end,
		})
	end
	local debut = serveur.temps
	repeat
		serveur.avancer(0.5)
	until finis[1] or finis[2] or serveur.temps - debut > 600
	temps += serveur.temps - debut
	if finis[1] == finis[2] then
		nuls += 1
	else
		gagne[if finis[2] then 1 else 2] += 1
	end
	for _, m in robots do
		IAService.retirer(m.Name)
	end
	serveur.avancer(0.2)
end
assert(#serveur.erreurs == 0, table.concat(serveur.erreurs, "\n"))
local vus = {}
for quoi, n in uses do
	table.insert(vus, `{quoi} {n}`)
end
table.sort(vus)
print(`{cle} niveau {niveau} : {a} {gagne[1]} - {gagne[2]} {b} ({nuls} nuls), {math.round(temps / duels)} s par duel · {table.concat(vus, ", ")}`)
process.exit(0)

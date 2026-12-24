--[[
	Une patte prise à un autre robot reste exactement la même : mêmes pièces, même outil, même blindage, mêmes couleurs, dans la pince, au sol,
	remontée sur un autre robot, puis sur l'épave de celui-ci. Le vrai CombatService donne les attributs, le vrai RobotPieces monte les pièces.
	  lune run dev/tests/pieces.test.luau
]]

local roblox = require("@lune/roblox")
local ecran = require("./lib/ecran")
local serveur = require("./lib/serveur")

-- ---- Ce que montre l'écran

local Fiche = ecran.charger("src/shared/Robots/ArachnideFiche.luau")
local ModifsFiche = ecran.charger("src/shared/Robots/ModifsFiche.luau")
local modeles = ecran.creer("Folder")
modeles.Name = "ModelesRobots"
for nom, fiche in { Arachnide = Fiche, Modifs = ModifsFiche, Chassis = ecran.charger("src/shared/Robots/ChassisFiche.luau"), Boss = ecran.charger("src/shared/Robots/BossFiche.luau") } do
	local source = ecran.creer("Folder")
	source.Name, source.Parent = nom, modeles
	for _, p in fiche.Pieces do
		local part = ecran.creer("Part")
		part.Name = p.Nom
		part:SetAttribute("Segment", p.Segment)
		part:SetAttribute("Place", roblox.CFrame.new())
		part.Parent = source
	end
end
ecran.communs.ModelesRobots, ecran.communs.Peintures = modeles, ecran.creer("Folder")
local RobotPieces = ecran.charger("src/client/Controllers/RobotPieces.luau")
local Arachnide = ecran.charger("src/shared/Robots/Arachnide.luau")
local source = modeles:FindFirstChild("Arachnide")

local function resume(pieces: { any }, patte: number?): string
	local mots = {}
	for _, p in pieces do
		if p.Patte == patte then
			local c = p.Part.Color
			table.insert(mots, `{p.Part.Name} {p.Segment} {math.round(c.R * 255)}/{math.round(c.G * 255)}/{math.round(c.B * 255)}`)
		end
	end
	table.sort(mots)
	return table.concat(mots, "\n")
end
local function surRobot(x: any, i: number): string
	local dossier = ecran.creer("Folder")
	return resume(RobotPieces.assembler(dossier, source, "Arachnide", RobotPieces.habit(x), x:GetAttribute("Pattes")).Pieces, i)
end
local function detachee(fiche: any): string
	local liste = {}
	RobotPieces.membre(ecran.creer("Folder"), source, fiche:GetAttribute("Cote"), nil, fiche:GetAttribute("Outil"), RobotPieces.habit(fiche), liste)
	return resume(liste, nil)
end

-- ---- Le combat

serveur.garder("Arene")
serveur.lancer()
local Combat = serveur.charger("src/server/Services/CombatService.luau")
local Robots = serveur.charger("src/server/Services/RobotService.luau")
local Modifs = serveur.charger("src/shared/Robots/Modifs.luau")
local Liste = serveur.charger("src/shared/Cartes/Liste.luau")
local carte = Liste.Cartes.Arene
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local function robot(nom: string, x: number, equipe: number, choix: any): any
	local place = CFrame.new(carte.Centre + Vector3.new(x, 4.2, 60))
	local m = Robots.fabriquer(nom, nom, 0, place, equipe, Modifs.ecrire(choix))
	Combat.inscrire(m, nil, function() end)
	Robots.placer(m)
	return m
end
local function membres(genre: string): { any }
	local liste = {}
	for _, f in serveur.monde:FindFirstChild("Membres"):GetChildren() do
		if f:GetAttribute("Genre") == genre then
			table.insert(liste, f)
		end
	end
	return liste
end
local function vider()
	serveur.charger("src/server/Services/MembreService.luau").vider(carte)
end

local teintes = {}
for _, z in Modifs.Zones do
	teintes[z.Cle] = z.Teintes
end
local essais, vues = 0, {}
for rang, blindage in { "Leger", "Pointes", "Lourd", "Standard" } do
	for i = 1, 8 do
		local choix = { Droite = "Marteau", Gauche = "Scie", Blindage = blindage, Coque = teintes.Coque[2 + rang].Cle, Noyau = teintes.Noyau[2].Cle, Lumiere = teintes.Lumiere[1 + rang].Cle }
		local a, b = robot("A", 0, 1, choix), robot("B", 9, 2, { Coque = teintes.Coque[#teintes.Coque].Cle })
		serveur.avancer(4)
		local avant = surRobot(a, i)
		assert(#avant > 40 and avant ~= surRobot(b, i), "les deux robots se ressemblent")
		-- La patte i de A tombe ; celle de B aussi, pour lui faire de la place, et B prend celle de A.
		local place = b.PrimaryPart.Position
		Combat.user(b, 1e3, i)
		vider()
		Combat.user(a, 1e3, i)
		serveur.avancer(3)
		local tombee = membres("Patte")
		assert(#tombee == 1, `{#tombee} pattes au sol`)
		assert(detachee(tombee[1]) == avant, `patte {i}, {blindage} : au sol, elle a changé\n{detachee(tombee[1])}\n--\n{avant}`)
		b.PrimaryPart.CFrame = CFrame.new(tombee[1]:GetAttribute("Place").Position * Vector3.new(1, 0, 1) + Vector3.new(0, place.Y, 0))
		serveur.avancer(0.1)
		local siennes = surRobot(b, i % 8 + 1)
		Combat.remettre(b)
		serveur.avancer(0.3)
		assert(#membres("Patte") == 0 and b:GetAttribute("Pattes"):sub(i, i) ~= "0", "B ne l'a pas prise")
		assert(surRobot(b, i) == avant, `patte {i}, {blindage} : sur l'autre robot, elle a changé\n{surRobot(b, i)}\n--\n{avant}`)
		assert(surRobot(b, i % 8 + 1) == siennes, "les autres pattes de B ont changé")
		-- B la perd à son tour, un autre la reprend : toujours la même. Puis l'épave de B la montre encore.
		if i % 2 == 0 then
			Combat.user(b, 1e3, i)
			assert(detachee(membres("Patte")[1]) == avant, "perdue une deuxième fois, elle a changé")
			assert(b:GetAttribute(`Patte{i}`) == nil)
		else
			Combat.user(b, 1e4)
			local epave = membres("Epave")[1]
			if epave:GetAttribute("Pattes"):sub(i, i) ~= "0" then
				assert(surRobot(epave, i) == avant, "sur l'épave, elle a changé")
				vues.Epave = true
			else
				local pareilles = 0
				for _, f in membres("Patte") do
					pareilles += if detachee(f) == avant then 1 else 0
				end
				assert(pareilles == 1, "tombée de l'épave, elle a changé")
				vues.Tombee = true
			end
		end
		a:Destroy()
		b:Destroy()
		vider()
		essais += 1
	end
end
assert(#serveur.erreurs == 0, serveur.erreurs[1])
assert(vues.Epave, "aucune épave vérifiée")
print(`pièces : OK, {essais} pattes reprises`)

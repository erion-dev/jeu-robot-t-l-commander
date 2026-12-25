--[[
	Le chargement des modèles, avec le vrai ModeleService et les vrais fichiers GLB : ce que Roblox rend peut avoir des noms changés, des noms
	en double, une pièce en moins, ou ne pas arriver du tout. Un robot ne disparaît jamais pour ça, et un modèle en retard finit par venir.
	  lune run dev/tests/modeles.test.luau
]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")
local V, C = roblox.Vector3.new, roblox.CFrame.new

-- Le temps va vingt fois plus vite.
local VITE = 20
ecran.taches = setmetatable({ wait = function(s: number?)
	return task.wait((s or 0) / VITE)
end }, { __index = task })

-- Les pièces d'un GLB, nommées comme Roblox le fait au pire : d'après la forme, sans son numéro.
local function pieces(nom: string): { { Nom: string, Forme: string } }
	local b = buffer.fromstring(fs.readFile(`assets/models/{nom}.glb`))
	local arbre = serde.decode("json", buffer.readstring(b, 20, buffer.readu32(b, 12)))
	local liste = {}
	for _, n in arbre.nodes do
		if n.mesh then
			table.insert(liste, { Nom = n.name, Forme = (arbre.meshes[n.mesh + 1].name:gsub("%.%d+$", "")) })
		end
	end
	return liste
end

local Assets = ecran.charger("src/shared/Assets.luau")
local FICHES = {
	Arachnide = "Robots/ArachnideFiche", Armes = "Robots/ArmesFiche", Modifs = "Robots/ModifsFiche", Boss = "Robots/BossFiche", Chassis = "Robots/ChassisFiche", Telecommande = "Film/TelecommandeFiche",
	Decor = "Cartes/DecorFiche", Forge = "Cartes/ForgeFiche", Abysse = "Cartes/AbysseFiche", Banquise = "Cartes/BanquiseFiche", Gare = "Cartes/GareFiche", Usine = "Cartes/UsineFiche", Tempete = "Cartes/TempeteFiche", Lune = "Cartes/LuneFiche",
}
for nom, chemin in FICHES do
	FICHES[nom] = ecran.charger(`src/shared/{chemin}.luau`)
	-- Dans chaque fichier envoyé, chaque forme porte le nom de sa pièce, et la fiche en connaît le nom.
	local connus = {}
	for _, x in pieces(nom) do
		assert(x.Nom == x.Forme, `{nom}.glb : la forme de {x.Nom} s'appelle {x.Forme}`)
		connus[x.Nom] = true
	end
	for _, x in FICHES[nom].Pieces do
		assert(connus[x.Nom], `{nom}.glb n'a pas {x.Nom}`)
	end
end

-- ---- Ce que rend Roblox. `abimer(nom, liste)` change les pièces ; `pannes[nom]` : essais ratés d'abord.
local TOUR = C(5, 40, -7) * roblox.CFrame.Angles(0, math.pi / 2, 0)
local pannes: { [string]: number } = {}
local abimer: (string, { any }) -> () = function() end
local essais: { [string]: number } = {}
ecran.services.InsertService = { LoadAsset = function(_, id: number)
	local nom = assert((function()
		for n, i in Assets.Modeles do
			if i == id then
				return n
			end
		end
		return nil
	end)(), "id inconnu")
	essais[nom] = (essais[nom] or 0) + 1
	assert(essais[nom] > (pannes[nom] or 0), "HTTP 500")
	local liste = {}
	for _, x in FICHES[nom].Pieces do
		table.insert(liste, { Nom = x.Nom, CFrame = TOUR * C(x.Envoi * 3.7), Size = x.Taille * 3.7 })
	end
	abimer(nom, liste)
	local m = ecran.creer("Model")
	for _, x in liste do
		local p = ecran.creer("MeshPart", { ClearAllChildren = function() end })
		p.Name, p.CFrame, p.Size, p.Parent = x.Nom, x.CFrame, x.Size, m
	end
	return m
end }
local surfaces = ecran.creer("Folder", { Name = "Surfaces" })
for _, x in serde.decode("json", fs.readFile("assets/Surfaces.model.json")).Children do
	ecran.creer("SurfaceAppearance", { Name = x.Name }).Parent = surfaces
	for _, carte in { "ColorMap", "NormalMap", "MetalnessMap", "RoughnessMap" } do
		assert(tostring(x.Properties[carte]):match("^rbxassetid://%d+$"), `{x.Name} n'a pas de {carte}`)
	end
end
ecran.services.ServerStorage = { Surfaces = surfaces }

local function lancer(): any
	table.clear(essais)
	ecran.charger("src/server/Services/ModeleService.luau").charger()
	return ecran.communs.ModelesRobots
end

-- 1. Tout va bien.
local dossier = lancer()
task.wait(0.1)
for nom, fiche in FICHES do
	local m = assert(dossier:FindFirstChild(nom), `{nom} n'est pas arrivé`)
	assert(#m:GetChildren() == #fiche.Pieces and m:GetAttribute("Pieces") == #fiche.Pieces, `{nom} : {#m:GetChildren()} pièces`)
	for _, x in fiche.Pieces do
		local p = m:FindFirstChild(x.Nom)
		if nom ~= "Arachnide" and not x.Segment:match("^Pince") and x.Segment ~= "Tete" then
			assert((p.CFrame.Position - x.Centre).Magnitude < 1e-2, `{nom}, {x.Nom} : pas à sa place`)
		end
	end
end

-- 2. Comme dans la version 0.34.0 : deux pièces du châssis portent le nom d'une autre. Et pire.
abimer = function(nom, liste)
	local par: { [string]: any } = {}
	for _, x in liste do
		par[x.Nom] = x
	end
	if nom == "Chassis" then
		par.ScorpionInt_Corps.Nom, par.CrabeInt_Corps.Nom = "ScorpionExt_Corps", "CrabeExt_Corps"
	elseif nom == "Modifs" then
		liste[3].Nom, liste[9].Nom, liste[20].Nom = "Object_12", "Mesh", "Mesh"
	elseif nom == "Decor" then
		table.remove(liste, 4) -- perdue
	end
end
pannes = { Gare = 2, Forge = 4 } -- l'une arrive au troisième essai, l'autre bien plus tard
dossier = lancer()
task.wait(0.4)
for _, nom in { "Chassis", "Modifs", "Arachnide", "Gare" } do
	local m = assert(dossier:FindFirstChild(nom), `{nom} n'est pas arrivé`)
	for _, x in FICHES[nom].Pieces do
		local p = assert(m:FindFirstChild(x.Nom), `{nom} : {x.Nom} n'a pas été retrouvée`)
		if nom ~= "Arachnide" and not x.Segment:match("^Pince") and x.Segment ~= "Tete" then
			assert((p.CFrame.Position - x.Centre).Magnitude < 0.6, `{nom}, {x.Nom} : retrouvée à la place d'une autre`)
		end
	end
end
local decor = assert(dossier:FindFirstChild("Decor"), "une pièce perdue a fait disparaître tout le décor")
assert(#decor:GetChildren() == #FICHES.Decor.Pieces - 1 and decor:GetAttribute("Pieces") == #FICHES.Decor.Pieces - 1, "le compte du décor")
assert(not dossier:FindFirstChild("Forge") and dossier:GetAttribute("Forge") == "Absent", "la Forge devait être annoncée absente")
task.wait(43 / VITE)
assert(dossier:FindFirstChild("Forge") and dossier:GetAttribute("Forge") == nil, "la Forge devait finir par arriver")
print("modèles : OK")
process.exit(0)

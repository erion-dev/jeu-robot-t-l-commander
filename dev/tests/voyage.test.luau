--[[
	Le voyage vers chaque carte, avec le vrai DecorController sur un faux écran : l'écran s'ouvre dès que le personnage est arrivé et que le
	décor est monté ET téléchargé, partout où le serveur peut le poser ; jamais avant. Un modèle que le serveur n'a pas (il le dit, ou pas) ne
	bloque rien, et le décor se refait quand il arrive.
	  lune run dev/tests/voyage.test.luau
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")
local Enum = roblox.Enum :: any
local Vector3 = roblox.Vector3
local rien = function() end

local espace = ecran.creer("Folder", { Name = "Workspace" })
local arene = ecran.creer("Folder")
arene.Name, arene.Parent = "Arene", espace
local personnage, racine = ecran.creer("Model"), ecran.creer("Part")
local joueur = ecran.creer("Folder", { Name = "Ana", UserId = 7, Character = personnage })
local ecrans = ecran.creer("Folder")
ecrans.Name, ecrans.Parent = "PlayerGui", joueur
racine.Name, racine.Parent = "HumanoidRootPart", personnage
local ouvertures = {}
ecran.services = {
	Workspace = espace, Players = { LocalPlayer = joueur, GetPlayers = function() return { joueur } end }, Lighting = ecran.creer("Lighting"),
	SoundService = ecran.creer("Folder"), RunService = ecran.creer("Folder"), GuiService = { TouchControlsEnabled = true },
	ContextActionService = { BindAction = rien, UnbindAction = rien, BindActionAtPriority = rien }, ContentProvider = { PreloadAsync = rien },
	TweenService = { Create = function(_, o, _, buts)
		return { Play = function()
			for cle, valeur in buts do
				o[cle] = valeur
			end
		end }
	end },
	UserInputService = setmetatable({ TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true }, { __index = ecran.creer("Folder", { GetLastInputType = function() return Enum.UserInputType.Keyboard end }) }) :: any,
}
local CO = "src/client/Controllers/"
ecran.modules[CO .. "Annonce.luau"] = { preparer = rien, cacher = rien, montrer = function(titre) table.insert(ouvertures, titre) end }
ecran.modules[CO .. "SonController.luau"] = { boucle = function() return {} end, doser = rien, jouer = rien, ambiance = rien }
ecran.modules[CO .. "EffetsCarte.luau"] = { lointain = rien } -- les éclairs au loin ne changent rien au voyage
ecran.communs.Parties = ecran.creer("Folder")
ecran.communs.Scrutin = ecran.creer("Folder")
-- Les modèles, comme ModeleService les range. `lenteur` : secondes pour télécharger la forme d'une pièce ; `retenus` : pas encore sur le serveur.
local lenteur = 0
local telecharges: { [string]: number } = {}
ecran.services.ContentProvider = { PreloadAsync = function(_, liste)
	if lenteur > 0 then
		task.wait(lenteur)
	end
	for _, x in liste do
		local nom = if x.Parent then x.Parent.Name else "?"
		telecharges[nom] = (telecharges[nom] or 0) + 1
	end
end }
local modeles = ecran.creer("Folder")
modeles.Name = "ModelesRobots"
local dossiers: { [string]: any } = {}
for nom, chemin in {
	Arachnide = "Robots/ArachnideFiche", Modifs = "Robots/ModifsFiche", Chassis = "Robots/ChassisFiche", Boss = "Robots/BossFiche", Armes = "Robots/ArmesFiche",
	Decor = "Cartes/DecorFiche", Forge = "Cartes/ForgeFiche", Abysse = "Cartes/AbysseFiche", Banquise = "Cartes/BanquiseFiche", Gare = "Cartes/GareFiche", Usine = "Cartes/UsineFiche", Tempete = "Cartes/TempeteFiche", Lune = "Cartes/LuneFiche",
} do
	local d = ecran.creer("Folder")
	d.Name = nom
	local pieces = ecran.charger(`src/shared/{chemin}.luau`).Pieces
	d:SetAttribute("Pieces", #pieces)
	for _, x in pieces do
		local p = ecran.creer("Part")
		p.Name, p.Size, p.Parent = x.Nom, x.Taille, d
		p:SetAttribute("Place", roblox.CFrame.new(x.Centre))
		p:SetAttribute("Segment", x.Segment)
	end
	dossiers[nom] = d
	if nom ~= "Gare" and nom ~= "Chassis" and nom ~= "Banquise" then -- ceux-là arrivent en retard, ou jamais
		d.Parent = modeles
	end
end
ecran.communs.ModelesRobots = modeles

local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
for _, nom in Liste.Ordre do
	local d = ecran.creer("Folder")
	d.Name, d.Parent = nom, arene
end
local Decor = ecran.charger(CO .. "DecorController.luau")
local rideau: any = nil
local function ouvert(): boolean
	return rideau.BackgroundTransparency == 1
end
-- Secondes de noir, le personnage posé là par le serveur `retard` secondes après l'annonce.
local function voyager(nom: string, place: any, retard: number): number
	local debut = os.clock()
	task.spawn(function() -- le faux écran attend ceux qui suivent un attribut
		joueur:SetAttribute("Carte", nom)
	end)
	assert(not ouvert(), `{nom} : pas d'écran noir`)
	task.wait(retard)
	assert(not ouvert(), `{nom} : le rideau s'ouvre avant que le personnage arrive`)
	racine.CFrame = roblox.CFrame.new(place)
	racine.Position = place
	while not ouvert() and os.clock() - debut < 8 do
		task.wait()
	end
	return os.clock() - debut
end

local ok, erreur = xpcall(function()
	local hangar = Liste.Cartes[Liste.Accueil]
	racine.Position = hangar.Pilotes[1].Position + hangar.Centre + Vector3.new(0, 3, 0)
	joueur:SetAttribute("Carte", Liste.Accueil)
	Decor.surEntree(function() return false end)
	Decor.demarrer()
	rideau = ecran.tous(ecrans:FindFirstChild("Voyage"), "Frame")[1]
	local debut = os.clock()
	while not ouvert() and os.clock() - debut < 8 do
		task.wait()
	end
	assert(ouvert() and os.clock() - debut < 4, "le jeu démarre dans le noir")
	task.wait(0.1)
	assert((telecharges.Decor or 0) >= 33 and (telecharges.Arachnide or 0) >= 29, "le hangar s'ouvre sans avoir tout téléchargé")
	assert((telecharges.Modifs or 0) >= 45, "le garage n'est pas téléchargé d'avance")
	modeles:SetAttribute("Chassis", "Absent")
	-- La Banquise : sa forme arrive pendant le voyage, morceau par morceau. On n'ouvre pas sur un sol nu.
	lenteur = 0.25
	task.delay(0.5, function()
		dossiers.Banquise.Parent = modeles
	end)
	local c = Liste.Cartes.Banquise
	local noir = voyager("Banquise", c.Pilotes[1].Position + c.Centre + Vector3.new(0, 3, 0), 0)
	assert(ouvert() and telecharges.Banquise == 15, `la Banquise s'ouvre avec {telecharges.Banquise} formes sur 15`)
	assert(noir > 0.9 and noir < 2.5, `la Banquise : {noir} s`)
	lenteur = 0
	-- La Gare : le serveur dit qu'il ne l'a pas. On y va quand même, tout de suite ; quand elle arrive, son décor se refait sous nos yeux.
	modeles:SetAttribute("Gare", "Absent")
	c = Liste.Cartes.Gare
	noir = voyager("Gare", c.Pilotes[1].Position + c.Centre + Vector3.new(0, 3, 0), 0)
	assert(ouvert() and noir < 1.2, `sans son modèle, la gare fait attendre {noir} s`)
	local avant = #Decor.dossier():GetChildren()
	modeles:SetAttribute("Gare", nil)
	dossiers.Gare.Parent = modeles
	task.wait(1)
	assert(ouvert() and #Decor.dossier():GetChildren() > avant + 20 and Decor.dossier().Parent, "la gare arrivée en retard ne se montre pas")
	for _, nom in { "Arene", "Casse", "Fonderie", "Entrepot", "Abysses", "Niveau0", "Banquise", "Gare", "Usine", "Tempete", "Lune", "Hangar", "Arene" } do
		local c = Liste.Cartes[nom]
		local pire = 0
		for i, place in c.Pilotes do
			if i > 1 and i < #c.Pilotes and #c.Pilotes > 4 and i % 3 ~= 0 then
				continue
			end
			-- Chaque place du public, depuis une autre carte.
			local autre = if nom == "Casse" then "Arene" else "Casse"
			if joueur:GetAttribute("Carte") ~= autre then
				voyager(autre, Liste.Cartes[autre].Pilotes[1].Position + Liste.Cartes[autre].Centre, 0)
			end
			pire = math.max(pire, voyager(nom, place.Position + c.Centre + Vector3.new(0, 3, 0), 0.1))
		end
		print(`{nom} : {math.round(pire * 100) / 100} s de noir au plus`)
		assert(pire < 1, `{nom} : {pire} s d'écran noir`)
	end
	print("voyage : OK")
end, function(x)
	return debug.traceback(tostring(x))
end)
if not ok then
	print(erreur)
end
process.exit(if ok then 0 else 1)

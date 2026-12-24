--[[
	Le voyage vers chaque carte, avec le vrai DecorController sur un faux écran : l'écran noir s'ouvre dès que le personnage est arrivé et
	que le décor est là, partout où le serveur peut le poser ; jamais avant, et jamais au bout du délai de secours.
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
ecran.modules[CO .. "RobotPieces.luau"] = { source = rien }
ecran.communs.Parties = ecran.creer("Folder")
-- Les modèles du décor : sans eux, on verrait les boîtes solides. Ils mettent `lenteur` à arriver.
local lenteur = 0
ecran.communs.ModelesRobots = { WaitForChild = function(_, nom)
	if lenteur > 0 then
		task.wait(lenteur)
	end
	local modele = ecran.creer("Folder")
	modele.Name = nom
	return setmetatable({ GetChildren = function() return {} end, WaitForChild = rien }, { __index = modele })
end }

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
	for _, nom in { "Arene", "Casse", "Fonderie", "Entrepot", "Abysses", "Niveau0", "Banquise", "Gare", "Hangar", "Arene" } do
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

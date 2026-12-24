--[[
	Garage : le vrai menu sur un faux écran (lib/ecran). Chaque pièce et chaque couleur se choisit, le choix part au serveur, le robot du plateau
	est remonté, et rien ne se recouvre.
	  lune run dev/tests/garage.test.luau [vues.json]    puis python3 tools/apercu_menu.py vues.json image.png 2 1280x720
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")

local Enum = roblox.Enum :: any
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame
local rien = function() end
local PC, TELEPHONE = { 1280, 720 }, { 844, 354 }

local joueur = ecran.creer("Folder", { Name = "Moi", UserId = 42, Character = false })
joueur:SetAttribute("Carte", "Hangar")
local dossier = ecran.creer("Folder")
dossier.Name = "PlayerGui"
dossier.Parent = joueur
ecran.services.Players = { LocalPlayer = joueur, GetPlayers = function()
	return { joueur }
end }
local images: { [string]: any } = {}
ecran.services.RunService = setmetatable({ BindToRenderStep = function(_, nom, _, faire)
	images[nom] = faire
end }, { __index = ecran.creer("Folder") })
ecran.services.GuiService = { TouchControlsEnabled = true }
ecran.services.SoundService = ecran.creer("Folder")
ecran.services.ContextActionService = { BindAction = rien, BindActionAtPriority = rien, UnbindAction = rien }
ecran.services.UserInputService = setmetatable({ KeyboardEnabled = true, MouseEnabled = true, MouseIconEnabled = false, TouchEnabled = false, GetLastInputType = function()
	return Enum.UserInputType.Keyboard
end, GetStringForKeyCode = function()
	return ""
end }, { __index = ecran.creer("Folder") })
local robots = ecran.creer("Folder")
robots.Name = "Robots"
local camera = { ViewportSize = Vector2.new(1280, 720), CFrame = CFrame.new(), CameraType = Enum.CameraType.Custom, FieldOfView = 70 }
ecran.services.Workspace = { Terrain = ecran.creer("Folder"), CurrentCamera = camera, GetServerTimeNow = os.clock, WaitForChild = function()
	return robots
end }

local C = "src/client/Controllers/"
local arene, montages = false, 0
ecran.modules[C .. "DecorController.luau"] = { arene = function()
	return arene
end }
ecran.modules[C .. "SonController.luau"] = { jouer = rien }
ecran.modules[C .. "ViseeController.luau"] = { liberer = rien }
ecran.modules[C .. "AnimationController.luau"] = { piquer = function() end, rhabiller = function()
	montages += 1
end }
ecran.modules[C .. "RobotPieces.luau"] = { forme = function(parent)
	local p = ecran.creer("Part")
	p.Parent = parent
	return p
end }
local envoye: any = nil
ecran.communs.Preferences = ecran.creer("Folder", { Name = "Preferences", FireServer = function(_, valeurs)
	envoye = valeurs.Robot
end, OnClientEvent = { Connect = rien } })
local Preferences = ecran.charger(C .. "PreferencesController.luau")
Preferences.demarrer()
local Modifs = ecran.charger("src/shared/Robots/Modifs.luau")
ecran.charger(C .. "GarageController.luau").demarrer()
task.wait(0.05)

local gui = dossier:WaitForChild("Garage")
local autre = ecran.creer("ScreenGui", { Name = "Emotes", Enabled = true })
autre.Parent = dossier
local ouvrir, menu = gui:WaitForChild("Ouvrir"), gui:WaitForChild("Menu")
local robot = robots:WaitForChild("RobotGarage")
local vues: { any } = {}
local function photo(nom: string, taille: { number })
	table.insert(vues, { Nom = nom, Bas = 0, Taille = taille, Arbre = ecran.arbre(gui) })
end
local function image()
	images.GarageRobot(1 / 60)
	images.GarageVue(1 / 60)
end

-- Rien ne se recouvre dans le menu : chaque page, avec la colonne et les boutons du bas.
local function cadres(o: any, x: number, y: number, liste: { any })
	for _, e in o:GetChildren() do
		if e:IsA("GuiObject") and e.Visible then
			local a, b = x + e.Position.X.Offset, y + e.Position.Y.Offset
			if e:IsA("ImageButton") then
				table.insert(liste, { Nom = e.Name, X = a, Y = b, X2 = a + e.Size.X.Offset, Y2 = b + e.Size.Y.Offset })
			elseif e:IsA("Frame") and e.Name ~= "Trait" then
				if e.Name == "Fiche" then
					table.insert(liste, { Nom = e.Name, X = a, Y = b, X2 = a + e.Size.X.Offset, Y2 = b + e.Size.Y.Offset })
				else
					cadres(e, a, b, liste)
				end
			end
		end
	end
end
local function verifier(page: string)
	local liste = {}
	cadres(menu, 0, 0, liste)
	for i, a in liste do
		if a.Nom ~= "Fermer" then
			assert(a.X >= 12 and a.Y >= 52 and a.X2 <= menu.Size.X.Offset - 12 and a.Y2 <= menu.Size.Y.Offset - 10, `{page} : {a.Nom} sort du menu`)
		end
		for k = i + 1, #liste do
			local b = liste[k]
			assert(a.Nom == "Fermer" or b.Nom == "Fermer" or math.min(a.X2, b.X2) <= math.max(a.X, b.X) or math.min(a.Y2, b.Y2) <= math.max(a.Y, b.Y), `{page} : {a.Nom} et {b.Nom} se recouvrent`)
		end
	end
end

for i, taille in { PC, TELEPHONE } do
	ecran.taille = Vector2.new(taille[1], taille[2])
	camera.ViewportSize = Vector2.new(taille[1], taille[2] + 36)
	image()
	assert(ouvrir.Visible and not menu.Visible)
	ecran.tirer(ouvrir, "Activated")
	image()
	assert(menu.Visible and Preferences.bloque() and camera.CameraType == Enum.CameraType.Scriptable, "le garage ne s'ouvre pas")
	-- La caméra voit le robot, depuis l'allée.
	local r = robot:WaitForChild("Racine").CFrame.Position
	local vu = camera.CFrame:PointToObjectSpace(r)
	assert(vu.Z < -13 and vu.Z > -32 and math.abs(vu.Y) < 3, `caméra mal placée : {vu}`)
	assert(not autre.Enabled and not ecran.services.GuiService.TouchControlsEnabled, "le reste de l'écran n'est pas rangé")
	local tient = menu:FindFirstChildOfClass("UIScale").Scale
	assert(menu.Size.X.Offset * tient <= taille[1] * 0.56 and menu.Size.Y.Offset * tient <= taille[2], "trop grand")
	envoye = nil
	local fois = montages
	for _, liste in { Modifs.Emplacements, Modifs.Zones } :: { any } do
		for _, x in liste do
			ecran.tirer(menu:WaitForChild(x.Cle), "Activated")
			local page = menu:WaitForChild(`Page{x.Cle}`)
			assert(page.Visible, x.Cle)
			for n = #(x.Choix or x.Teintes), 1, -1 do
				local choix = if x.Choix then x.Choix[n] else x.Teintes[n].Cle
				ecran.tirer(page:WaitForChild(choix), "Activated")
				assert(Modifs.lire(robot:GetAttribute("Equipement"))[x.Cle] == choix and Modifs.lire(Preferences.valeurs().Robot)[x.Cle] == choix, `{x.Cle} {choix}`)
				assert(page:WaitForChild(choix):WaitForChild("Choisi").Visible)
				if n == math.min(5, #(x.Choix or x.Teintes)) then
					verifier(x.Cle)
					if x.Cle == "Droite" or x.Cle == "Canon" or x.Cle == "Coque" then
						photo(`{x.Nom}, {if i == 1 then "PC" else "téléphone"}`, taille)
					end
				end
				image()
			end
		end
	end
	assert(montages > fois + 40, "le robot du plateau n'est pas remonté")
	assert(robot:GetAttribute("Equipement") == Modifs.ecrire(Modifs.Defaut))
	ecran.tirer(menu:WaitForChild("Hasard"), "Activated")
	image()
	local hasard = robot:GetAttribute("Equipement")
	assert(envoye == nil, "le choix part avant la fermeture")
	ecran.tirer(menu:WaitForChild("Fermer"), "Activated")
	image()
	assert(autre.Enabled and ecran.services.GuiService.TouchControlsEnabled, "l'écran n'est pas remis")
	task.wait(1.2) -- un envoi par seconde
	assert(not menu.Visible and not Preferences.bloque() and envoye == hasard and camera.CameraType == Enum.CameraType.Custom, "mal fermé")
	ecran.tirer(ouvrir, "Activated")
	ecran.tirer(menu:WaitForChild("Origine"), "Activated")
	assert(robot:GetAttribute("Equipement") == Modifs.ecrire(Modifs.Defaut))
	ecran.tirer(menu:WaitForChild("Fermer"), "Activated")
end
-- Le curseur qui passe sur un bouton l'éclaire à peine, et sa couleur revient quand il s'en va.
local function ecartCouleur(a: any, b: any): number
	return math.max(math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B))
end
local survoles = 0
for _, b in ecran.tous(menu, "ImageButton") do
	local avant = b.ImageColor3
	ecran.tirer(b, "InputBegan", { UserInputType = Enum.UserInputType.MouseMovement })
	assert(ecartCouleur(b.ImageColor3, avant) < 0.17, `{b.Name} change de couleur sous le curseur`)
	ecran.tirer(b, "InputEnded", { UserInputType = Enum.UserInputType.MouseMovement })
	assert(ecartCouleur(b.ImageColor3, avant) < 0.005, `{b.Name} perd sa couleur après le curseur`)
	survoles += 1
end
assert(survoles > 60, `{survoles} boutons essayés`)
-- Partir dans une arène le ferme.
ecran.tirer(ouvrir, "Activated")
arene = true
joueur:SetAttribute("Carte", "Arene")
image()
assert(not menu.Visible and not ouvrir.Visible, "le garage reste ouvert dans une arène")

if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", vues))
end
print("garage : OK")
process.exit(0)

--!strict
-- Réglages du joueur sur cet écran : les reçoit du serveur, prévient les autres quand ils changent, et branche les actions du jeu
-- sur les touches choisies (`lier`). Tant qu'un menu ou la cinématique est ouvert (`bloquer`), aucune action ne part.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)

local PreferencesController = {}

export type Appareil = "Clavier" | "Manette" | "Tactile"
type Agir = (Enum.UserInputState, InputObject) -> Enum.ContextActionResult?
type Lien = { Action: string, Nom: string, Faire: Agir, Priorite: number?, Toujours: boolean }

local NOMS: { [string]: string } = {
	[""] = "—",
	MouseButton1 = "Clic gauche", MouseButton2 = "Clic droit", MouseButton3 = "Clic molette",
	Space = "Espace", LeftShift = "Maj", RightShift = "Maj droite", LeftControl = "Ctrl", RightControl = "Ctrl droite",
	LeftAlt = "Alt", RightAlt = "Alt Gr", CapsLock = "Verr Maj", Return = "Entrée", Backspace = "Retour", Insert = "Inser",
	Delete = "Suppr", Home = "Début", End = "Fin", PageUp = "Page haut", PageDown = "Page bas",
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	ButtonL3 = "Appui stick gauche", ButtonR3 = "Appui stick droit", DPadUp = "Croix haut", DPadDown = "Croix bas",
	DPadLeft = "Croix gauche", DPadRight = "Croix droite",
}

local valeurs = Preferences.defaut()
local recues = false
local suiveurs: { (Preferences.Valeurs) -> () } = {}
local liens: { Lien } = {}
local blocages: { [string]: boolean } = {}
local groupe: SoundGroup

function PreferencesController.valeurs(): Preferences.Valeurs
	return valeurs
end

-- true quand les réglages gardés par le serveur sont arrivés.
function PreferencesController.recues(): boolean
	return recues
end

-- Appelé tout de suite, puis à chaque changement de réglage ou d'appareil (clavier, manette, doigts).
function PreferencesController.surChangement(faire: (Preferences.Valeurs) -> ())
	table.insert(suiveurs, faire)
	faire(valeurs)
end

-- Groupe de tous les sons du jeu : son volume est celui des réglages.
function PreferencesController.sons(): SoundGroup
	return groupe
end

function PreferencesController.appareil(): Appareil
	local type = UserInputService:GetLastInputType()
	if type.Name:match("^Gamepad") then
		return "Manette"
	elseif type == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		return "Tactile"
	end
	return "Clavier"
end

-- Part du mouvement de la vue à garder, et haut et bas inversés ? La souris a déjà la sienne, donnée à Roblox.
function PreferencesController.sensibilite(): (number, boolean)
	local type = UserInputService:GetLastInputType()
	local facteur = if type.Name:match("^Gamepad") then valeurs.Stick elseif type == Enum.UserInputType.Touch then valeurs.Doigt else 1
	return facteur, valeurs.Inverse
end

local function entree(nom: string): Enum.KeyCode | Enum.UserInputType
	return if nom:match("^MouseButton") then (Enum.UserInputType :: any)[nom] else (Enum.KeyCode :: any)[nom]
end

-- Nom d'une touche à l'écran. Une lettre est donnée par sa place sur le clavier : on montre celle du clavier du joueur.
function PreferencesController.nomDe(touche: string): string
	if NOMS[touche] then
		return NOMS[touche]
	end
	local ok, lettre = pcall(function()
		return UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[touche])
	end)
	return if ok and lettre ~= "" then lettre:upper() else touche
end

-- Touche d'une action, pour l'appareil utilisé en ce moment ("" : aucune, ou des doigts).
function PreferencesController.touche(action: string, appareil: Appareil?): string
	local ici = appareil or PreferencesController.appareil()
	local paire = valeurs.Touches[action]
	return if not paire or ici == "Tactile" then "" else (paire :: any)[ici]
end

-- « (R) » après le nom d'un bouton, ou rien s'il n'a pas de touche ici.
function PreferencesController.indice(action: string): string
	local t = PreferencesController.touche(action)
	return if t == "" then "" else ` ({PreferencesController.nomDe(t)})`
end

local function brancher(l: Lien)
	ContextActionService:UnbindAction(l.Nom)
	local paire = valeurs.Touches[l.Action]
	local entrees: { any } = {}
	for _, t in { paire.Clavier, paire.Manette } do
		if t ~= "" then
			table.insert(entrees, entree(t))
		end
	end
	if #entrees == 0 then
		return
	end
	local function agir(_: string, etat: Enum.UserInputState, objet: InputObject): Enum.ContextActionResult
		-- Relâcher passe toujours : rien ne reste enfoncé derrière un menu.
		if etat == Enum.UserInputState.Begin and next(blocages) and not l.Toujours then
			return Enum.ContextActionResult.Pass
		end
		return l.Faire(etat, objet) or Enum.ContextActionResult.Pass
	end
	if l.Priorite then
		ContextActionService:BindActionAtPriority(l.Nom, agir, false, l.Priorite, table.unpack(entrees))
	else
		ContextActionService:BindAction(l.Nom, agir, false, table.unpack(entrees))
	end
end

-- Branche une action sur ses touches, et la rebranche quand le joueur en change. `toujours` : marche aussi dans un menu.
function PreferencesController.lier(action: string, faire: Agir, priorite: number?, toujours: boolean?)
	local l: Lien = { Action = action, Nom = `Jeu{action}`, Faire = faire, Priorite = priorite, Toujours = toujours == true }
	table.insert(liens, l)
	brancher(l)
end

-- Un menu ou la cinématique prend la main.
function PreferencesController.bloquer(nom: string, oui: boolean)
	blocages[nom] = if oui then true else nil
end

function PreferencesController.bloque(): boolean
	return next(blocages) ~= nil
end

-- Un autre menu que celui-ci est ouvert.
function PreferencesController.pris(nom: string): boolean
	for autre in blocages do
		if autre ~= nom then
			return true
		end
	end
	return false
end

local function appliquer()
	groupe.Volume = valeurs.Volume / 100
	UserInputService.MouseDeltaSensitivity = valeurs.Souris
	for _, faire in suiveurs do
		task.spawn(faire, valeurs)
	end
end

-- Le menu vient de modifier `valeurs`. `touches` : au moins une touche a changé.
function PreferencesController.changer(touches: boolean?)
	valeurs = Preferences.valider(valeurs)
	if touches then
		for _, l in liens do
			brancher(l)
		end
	end
	appliquer()
end

function PreferencesController.reinitialiser()
	valeurs = Preferences.defaut()
	PreferencesController.changer(true)
end

-- Le serveur n'en lit qu'un par seconde : trop tôt, il part un peu après.
local dernier, prevu = -math.huge, false

function PreferencesController.envoyer()
	local reste = 1.1 - (os.clock() - dernier)
	if prevu then
		return
	elseif reste > 0 then
		prevu = true
		task.delay(reste, function()
			prevu = false
			PreferencesController.envoyer()
		end)
		return
	end
	local evenement = ReplicatedStorage:FindFirstChild("Preferences") :: RemoteEvent?
	if evenement then
		dernier = os.clock()
		evenement:FireServer(valeurs)
	end
end

function PreferencesController.demarrer()
	groupe = Instance.new("SoundGroup")
	groupe.Name = "Jeu"
	groupe.Parent = SoundService
	appliquer()
	local ici = PreferencesController.appareil()
	UserInputService.LastInputTypeChanged:Connect(function()
		local apres = PreferencesController.appareil()
		if apres ~= ici then
			ici = apres
			appliquer()
		end
	end)
	task.spawn(function()
		local evenement = ReplicatedStorage:WaitForChild("Preferences") :: RemoteEvent
		evenement.OnClientEvent:Connect(function(gardees: any)
			valeurs = Preferences.valider(gardees)
			recues = true
			PreferencesController.changer(true)
		end)
	end)
end

return PreferencesController

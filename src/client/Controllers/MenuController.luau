--!strict
-- Menu du robot IA, dans une arène : choisir son niveau, l'invoquer ou le retirer ; rentrer au hangar, ouvrir les paramètres.
-- Dans le hangar, la même touche ouvre directement les paramètres : à la manette, ils n'ont pas la leur.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent
local Difficultes = require(ReplicatedStorage.Shared.Robots.Difficultes)
local DecorController = require(script.Parent.DecorController)
local PreferencesController = require(script.Parent.PreferencesController)
local ReglagesController = require(script.Parent.ReglagesController)
local ViseeController = require(script.Parent.ViseeController)

local MenuController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local LARGEUR = 320

local ouvert = false
local choisi = 2
local souris = true -- état du curseur avant l'ouverture
local cadre: Frame
local boutonMenu: TextButton
local boutonInvoquer: TextButton
local boutonRetirer: TextButton
local lignes: { [number]: TextButton } = {}
local evenement: RemoteEvent?

local montrer: (boolean) -> ()

local function niveauActuel(): number
	return if evenement then (evenement:GetAttribute(`Niveau_{DecorController.carte().Nom}`) or 0) :: number else 0
end

local function rafraichir()
	local actuel = Difficultes[niveauActuel()]
	boutonMenu.Text = (if actuel then `Robot IA : {actuel.Nom}` else "Invoquer un robot") .. PreferencesController.indice("Invoquer")
	boutonInvoquer.Text = if actuel then `REMPLACER PAR : {Difficultes[choisi].Nom:upper()}` else `INVOQUER : {Difficultes[choisi].Nom:upper()}`
	boutonRetirer.Visible = actuel ~= nil
	for i, ligne in lignes do
		local trait = ligne:FindFirstChildOfClass("UIStroke")
		if trait then
			trait.Enabled = i == choisi
		end
		ligne.BackgroundTransparency = if i == choisi then 0 else 0.55
	end
end

function montrer(oui: boolean)
	oui = oui and DecorController.arene()
	if oui == ouvert then
		return
	end
	ouvert = oui
	PreferencesController.bloquer("MenuRobot", oui)
	cadre.Visible = oui
	if oui then
		ContextActionService:BindActionAtPriority("FermerMenuRobot", function(_, etat)
			if etat == Enum.UserInputState.Begin then
				montrer(false)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 5, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction("FermerMenuRobot")
	end
	ViseeController.liberer(oui)
	if oui then
		souris = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = true
		rafraichir()
		local manette = UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil
		GuiService.SelectedObject = if manette then lignes[choisi] else nil
	else
		UserInputService.MouseIconEnabled = souris
		GuiService.SelectedObject = nil
	end
end

local function demander(niveau: number)
	if evenement then
		evenement:FireServer(niveau)
	end
	montrer(false)
end

function MenuController.rentrer()
	montrer(false)
	local retour = ReplicatedStorage:FindFirstChild("RetourHangar") :: RemoteEvent?
	if retour and DecorController.arene() then
		retour:FireServer()
	end
end

local function bouton(nom: string, parent: Instance, x: number, y: number, largeur: number, hauteur: number, couleur: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = nom
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(largeur, hauteur)
	b.BackgroundColor3 = couleur
	b.BorderSizePixel = 0
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.Parent = parent
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(0, 8)
	coin.Parent = b
	return b
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuRobot"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	boutonMenu = bouton("Ouvrir", gui, 0, 0, 200, 34, Color3.fromRGB(32, 35, 42))
	boutonMenu.AnchorPoint = Vector2.new(0.5, 0)
	boutonMenu.Position = UDim2.new(0.5, 0, 0, 58)
	boutonMenu.TextSize = 14
	boutonMenu.Selectable = false
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = Accent
	bord.Thickness = 2
	bord.Parent = boutonMenu
	boutonMenu.Activated:Connect(function()
		montrer(not ouvert)
	end)

	local hauteur = 46 + #Difficultes * 48 + 174
	cadre = Instance.new("Frame")
	cadre.Name = "Menu"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(LARGEUR, hauteur)
	cadre.BackgroundColor3 = FOND
	cadre.BackgroundTransparency = 0.05
	cadre.Active = true -- un clic sur le menu ne traverse pas
	cadre.Visible = false
	cadre.Parent = gui
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(0, 14)
	coin.Parent = cadre
	local echelle = Instance.new("UIScale")
	echelle.Parent = cadre
	-- Téléphone tenu à l'horizontale : le menu rétrécit pour tenir en hauteur.
	local function ajuster()
		echelle.Scale = math.clamp((gui.AbsoluteSize.Y - 16) / hauteur, 0.5, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)

	local titre = Instance.new("TextLabel")
	titre.BackgroundTransparency = 1
	titre.Position = UDim2.fromOffset(16, 10)
	titre.Size = UDim2.fromOffset(LARGEUR - 70, 28)
	titre.Font = Enum.Font.GothamBold
	titre.TextSize = 17
	titre.TextColor3 = Color3.new(1, 1, 1)
	titre.TextXAlignment = Enum.TextXAlignment.Left
	titre.Text = "Niveau du robot IA"
	titre.Parent = cadre
	local fermer = bouton("Fermer", cadre, LARGEUR - 42, 8, 32, 32, Color3.fromRGB(55, 60, 70))
	fermer.Text = "X"
	fermer.Modal = true -- rend la souris libre pendant le pilotage
	fermer.Activated:Connect(function()
		montrer(false)
	end)

	for i, niveau in Difficultes do
		local b = bouton(niveau.Nom, cadre, 14, 46 + (i - 1) * 48, LARGEUR - 28, 42, niveau.Couleur)
		b.RichText = true
		b.Text = `{niveau.Nom}\n<font size="12">{niveau.Texte}</font>`
		local trait = Instance.new("UIStroke")
		trait.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		trait.Color = Color3.new(1, 1, 1)
		trait.Thickness = 2
		trait.Parent = b
		b.Activated:Connect(function()
			choisi = i
			rafraichir()
		end)
		lignes[i] = b
	end
	local bas = 46 + #Difficultes * 48 + 2
	boutonInvoquer = bouton("Invoquer", cadre, 14, bas, LARGEUR - 28, 42, Accent)
	boutonInvoquer.Activated:Connect(function()
		demander(choisi)
	end)
	boutonRetirer = bouton("Retirer", cadre, 14, bas + 48, LARGEUR - 28, 32, Color3.fromRGB(55, 60, 70))
	boutonRetirer.Text = "Retirer le robot"
	boutonRetirer.TextSize = 14
	boutonRetirer.Activated:Connect(function()
		demander(0)
	end)
	local rentrer = bouton("Rentrer", cadre, 14, bas + 88, LARGEUR - 28, 34, Color3.fromRGB(36, 40, 48))
	rentrer.Text = "Retour au hangar"
	rentrer.TextSize = 14
	rentrer.Activated:Connect(MenuController.rentrer)
	local parametres = bouton("Parametres", cadre, 14, bas + 128, LARGEUR - 28, 34, Color3.fromRGB(36, 40, 48))
	parametres.Text = "Paramètres"
	parametres.TextSize = 14
	parametres.Activated:Connect(function()
		montrer(false)
		ReglagesController.montrer(true)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ajuster()
	rafraichir()
end

function MenuController.demarrer()
	interface()
	local function arriver()
		montrer(false)
		boutonMenu.Visible = DecorController.arene()
		rafraichir()
	end
	Players.LocalPlayer:GetAttributeChangedSignal("Carte"):Connect(arriver)
	arriver()
	task.spawn(function()
		local e = ReplicatedStorage:WaitForChild("Invoquer") :: RemoteEvent
		evenement = e
		e.AttributeChanged:Connect(rafraichir)
		rafraichir()
	end)
	PreferencesController.lier("Invoquer", function(etat)
		if etat ~= Enum.UserInputState.Begin or PreferencesController.pris("MenuRobot") then
			return nil
		elseif DecorController.arene() then
			montrer(not ouvert)
		elseif PreferencesController.appareil() == "Manette" then
			ReglagesController.montrer(true)
		end
		return nil
	end, nil, true)
	PreferencesController.surChangement(rafraichir)
end

return MenuController

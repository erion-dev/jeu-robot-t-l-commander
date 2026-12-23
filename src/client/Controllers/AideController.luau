--!strict
-- Touches du jeu à l'écran, selon ce que le joueur utilise (clavier, manette ou doigts) : la liste complète à droite, qu'on
-- cache avec H, et au-dessus du panneau ce qu'on peut faire tout de suite. CombatController dit quoi montrer.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent

local AideController = {}

export type Appareil = "Clavier" | "Manette" | "Tactile"
-- `Touche` : clé de TOUCHES. `Vif` : bat pour attirer l'œil.
export type Conseil = { Touche: string, Texte: string, Vif: boolean? }
type Touche = { Clavier: string | Enum.KeyCode | { Enum.KeyCode }, Manette: string, Tactile: string }
type Ligne = { Cadre: Frame, Fond: Frame, Touche: TextLabel, Texte: TextLabel }

local FOND = Color3.fromRGB(24, 27, 33)
local GRIS = Color3.fromRGB(55, 60, 70)
local BLANC = Color3.new(1, 1, 1)

-- Une lettre est donnée par sa place sur le clavier : l'écran montre celle du clavier du joueur (AZERTY, QWERTY...).
local TOUCHES: { [string]: Touche } = {
	Bouger = { Clavier = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }, Manette = "Stick gauche", Tactile = "Manche" },
	Frapper = { Clavier = "Clic gauche", Manette = "RT", Tactile = "COUP" },
	Saisir = { Clavier = "Maintenir clic", Manette = "Maintenir RT", Tactile = "ARRACHER" },
	Lancer = { Clavier = "Maintenir clic", Manette = "Maintenir RT", Tactile = "LANCER" },
	Laser = { Clavier = "Clic droit", Manette = "LT", Tactile = "TIR" },
	Mode = { Clavier = Enum.KeyCode.C, Manette = "Croix droite", Tactile = "RAFALE" },
	Bloquer = { Clavier = Enum.KeyCode.F, Manette = "LB", Tactile = "BLOQUER" },
	Sauter = { Clavier = "Espace", Manette = "A", Tactile = "SAUT" },
	Dash = { Clavier = "Maj", Manette = "RB", Tactile = "DASH" },
	Grenade = { Clavier = Enum.KeyCode.T, Manette = "Croix haut", Tactile = "GRENADE" },
	Remettre = { Clavier = Enum.KeyCode.G, Manette = "Croix bas", Tactile = "REMETTRE" },
	Invoquer = { Clavier = Enum.KeyCode.B, Manette = "Croix gauche", Tactile = "En haut" },
	Quitter = { Clavier = Enum.KeyCode.R, Manette = "Y", Tactile = "En haut" },
	Hangar = { Clavier = Enum.KeyCode.L, Manette = "Croix gauche", Tactile = "En haut" },
	Cacher = { Clavier = Enum.KeyCode.H, Manette = "Appui stick gauche", Tactile = "?" },
}
-- Ordre de la liste. Le texte de certaines lignes change en jeu (voir `montrer`).
local LISTE = {
	{ "Bouger", "Marcher" },
	{ "Frapper", "Frapper" },
	{ "Saisir", "Saisir, arracher, ramasser" },
	{ "Laser", "Laser" },
	{ "Mode", "Changer de laser" },
	{ "Bloquer", "Bloquer" },
	{ "Sauter", "Sauter (x2) · maintenir : voler" },
	{ "Dash", "Foncer" },
	{ "Grenade", "Grenade" },
	{ "Remettre", "Se remettre une patte" },
	{ "Invoquer", "Invoquer un robot" },
	{ "Quitter", "Lâcher la télécommande" },
	{ "Hangar", "Retour au hangar" },
	{ "Cacher", "Cacher les touches" },
}
local LARGEUR, HAUT_LIGNE = 268, 25

local gui: ScreenGui
local panneau: Frame
local taille: UIScale
local boutonAide: TextButton
local rangee: Frame
local tailleRangee: UIScale
local lignes: { [string]: Ligne } = {}
local appareil: Appareil = "Clavier"
local ouvert: boolean? -- choix du joueur ; nil : ouvert, sauf sur téléphone
local affiche = "" -- conseils déjà dessinés
local pastilles: { Frame } = {}

function AideController.appareil(): Appareil
	local type = UserInputService:GetLastInputType()
	if type.Name:match("^Gamepad") then
		return "Manette"
	elseif type == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		return "Tactile"
	end
	return "Clavier"
end

local function lettre(touche: Enum.KeyCode): string
	local l = UserInputService:GetStringForKeyCode(touche)
	return if l ~= "" then l:upper() else touche.Name
end

local function nomDe(cle: string): string
	local t: any = (TOUCHES[cle] :: any)[appareil]
	if typeof(t) == "EnumItem" then
		return lettre(t)
	elseif type(t) == "table" then
		local nom = ""
		for _, touche in t do
			nom ..= lettre(touche)
		end
		return nom
	end
	return t
end

local function arrondir(objet: Instance, rayon: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rayon)
	c.Parent = objet
end

local function ecrire(parent: Instance, corps: number, gras: boolean): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = if gras then Enum.Font.GothamBold else Enum.Font.GothamMedium
	t.TextSize = corps
	t.TextColor3 = BLANC
	t.Parent = parent
	return t
end

-- Dessin d'une touche de clavier, large comme son nom.
local function capsule(parent: Instance, haut: number, corps: number): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.AutomaticSize = Enum.AutomaticSize.X
	f.Size = UDim2.fromOffset(haut, haut)
	f.BackgroundColor3 = GRIS
	f.BorderSizePixel = 0
	f.Parent = parent
	arrondir(f, 6)
	local bord = Instance.new("UIStroke")
	bord.Color = BLANC
	bord.Transparency = 0.6
	bord.Parent = f
	local marge = Instance.new("UIPadding")
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 7), UDim.new(0, 7)
	marge.Parent = f
	local t = ecrire(f, corps, true)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, haut)
	return f, t
end

local function nommer()
	for cle, ligne in lignes do
		ligne.Touche.Text = nomDe(cle)
	end
	affiche = ""
end

-- Deux couleurs battent entre elles.
local function battre(a: Color3, b: Color3): Color3
	return a:Lerp(b, 0.5 + 0.5 * math.sin(os.clock() * 7))
end

-- `piloter` : le joueur commande un robot. `textes` : texte du moment pour certaines lignes ; `vives` : celles à utiliser
-- maintenant. `conseils` : ce qu'on peut faire tout de suite.
function AideController.montrer(piloter: boolean, textes: { [string]: string }, vives: { [string]: boolean }, conseils: { Conseil })
	local ici = AideController.appareil()
	if ici ~= appareil then
		appareil = ici
		nommer()
	end
	local tactile = appareil == "Tactile"
	local montre = ouvert
	if montre == nil then
		montre = not tactile
	end
	panneau.Visible = piloter and montre == true
	boutonAide.Visible = piloter and tactile
	rangee.Visible = piloter and #conseils > 0

	local camera = workspace.CurrentCamera
	local ecran = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local haut = #LISTE * HAUT_LIGNE + 40
	-- PC et manette : à droite, au-dessus de l'état de l'adversaire. Téléphone : au milieu, le temps de lire.
	panneau.AnchorPoint = if tactile then Vector2.new(0.5, 0.5) else Vector2.new(1, 1)
	panneau.Position = if tactile then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -12, 1, -224)
	taille.Scale = math.clamp((ecran.Y - (if tactile then 60 else 300)) / haut, 0.55, 1)
	-- La rangée tient entre les deux schémas du bas (ou du haut, sur téléphone) : elle rétrécit s'il le faut.
	local large = rangee.AbsoluteSize.X / tailleRangee.Scale
	tailleRangee.Scale = math.clamp((ecran.X - (if tactile then 350 else 470)) / math.max(large, 1), 0.5, if tactile then 0.8 else 1)
	rangee.Position = if tactile then UDim2.new(0.5, 0, 0, 172) else UDim2.new(0.5, 0, 1, -72)
	if panneau.Visible then
		for _, l in LISTE do
			local cle = l[1]
			local ligne = lignes[cle]
			ligne.Texte.Text = textes[cle] or l[2]
			ligne.Fond.BackgroundColor3 = if vives[cle] then battre(Accent, Color3.fromRGB(235, 70, 60)) else GRIS
			ligne.Texte.TextColor3 = if vives[cle] then Color3.fromRGB(255, 205, 150) else BLANC
		end
	end

	local cle = ""
	for _, c in conseils do
		cle ..= `{c.Touche}/{c.Texte}/{c.Vif};`
	end
	if cle ~= affiche then
		affiche = cle
		for _, enfant in rangee:GetChildren() do
			if enfant:IsA("GuiObject") then
				enfant:Destroy()
			end
		end
		table.clear(pastilles)
		for i, c in conseils do
			local groupe = Instance.new("Frame")
			groupe.AutomaticSize = Enum.AutomaticSize.X
			groupe.Size = UDim2.fromOffset(0, 38)
			groupe.BackgroundColor3 = FOND
			groupe.BackgroundTransparency = 0.25
			groupe.LayoutOrder = i
			groupe.Parent = rangee
			arrondir(groupe, 10)
			local ordre = Instance.new("UIListLayout")
			ordre.FillDirection = Enum.FillDirection.Horizontal
			ordre.VerticalAlignment = Enum.VerticalAlignment.Center
			ordre.SortOrder = Enum.SortOrder.LayoutOrder
			ordre.Padding = UDim.new(0, 8)
			ordre.Parent = groupe
			local marge = Instance.new("UIPadding")
			marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 6), UDim.new(0, 12)
			marge.Parent = groupe
			local fond, touche = capsule(groupe, 27, 15)
			fond.LayoutOrder = 1
			touche.Text = nomDe(c.Touche)
			local t = ecrire(groupe, 16, true)
			t.AutomaticSize = Enum.AutomaticSize.X
			t.Size = UDim2.fromOffset(0, 38)
			t.LayoutOrder = 2
			t.Text = c.Texte
			if c.Vif then
				table.insert(pastilles, groupe)
				fond.BackgroundColor3 = FOND
			end
		end
	end
	for _, p in pastilles do
		p.BackgroundColor3 = battre(Accent, Color3.fromRGB(235, 70, 60))
		p.BackgroundTransparency = 0
	end
end

local function basculer()
	ouvert = not panneau.Visible
end

function AideController.demarrer()
	gui = Instance.new("ScreenGui")
	gui.Name = "Aide"
	gui.ResetOnSpawn = false

	panneau = Instance.new("Frame")
	panneau.Name = "Touches"
	panneau.Size = UDim2.fromOffset(LARGEUR, 0)
	panneau.AutomaticSize = Enum.AutomaticSize.XY
	panneau.BackgroundColor3 = FOND
	panneau.BackgroundTransparency = 0.25
	panneau.Visible = false
	panneau.Parent = gui
	arrondir(panneau, 12)
	taille = Instance.new("UIScale")
	taille.Parent = panneau
	local marge = Instance.new("UIPadding")
	marge.PaddingTop, marge.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	marge.Parent = panneau
	local pile = Instance.new("UIListLayout")
	pile.SortOrder = Enum.SortOrder.LayoutOrder
	pile.Parent = panneau
	local titre = ecrire(panneau, 14, true)
	titre.Size = UDim2.fromOffset(LARGEUR - 24, 20)
	titre.TextXAlignment = Enum.TextXAlignment.Left
	titre.TextColor3 = Accent
	titre.Text = "TOUCHES"
	for i, l in LISTE do
		local cadre = Instance.new("Frame")
		cadre.BackgroundTransparency = 1
		cadre.AutomaticSize = Enum.AutomaticSize.X
		cadre.Size = UDim2.fromOffset(LARGEUR - 24, HAUT_LIGNE)
		cadre.LayoutOrder = i
		cadre.Parent = panneau
		local ordre = Instance.new("UIListLayout")
		ordre.FillDirection = Enum.FillDirection.Horizontal
		ordre.VerticalAlignment = Enum.VerticalAlignment.Center
		ordre.SortOrder = Enum.SortOrder.LayoutOrder
		ordre.Padding = UDim.new(0, 8)
		ordre.Parent = cadre
		local fond, touche = capsule(cadre, 20, 12)
		local texte = ecrire(cadre, 13, false)
		texte.AutomaticSize = Enum.AutomaticSize.X
		texte.Size = UDim2.fromOffset(0, HAUT_LIGNE)
		texte.TextXAlignment = Enum.TextXAlignment.Left
		texte.LayoutOrder = 2
		lignes[l[1]] = { Cadre = cadre, Fond = fond, Touche = touche, Texte = texte }
	end

	rangee = Instance.new("Frame")
	rangee.Name = "Conseils"
	rangee.AnchorPoint = Vector2.new(0.5, 1)
	rangee.AutomaticSize = Enum.AutomaticSize.X
	rangee.Size = UDim2.fromOffset(0, 38)
	rangee.BackgroundTransparency = 1
	rangee.Visible = false
	rangee.Parent = gui
	tailleRangee = Instance.new("UIScale")
	tailleRangee.Parent = rangee
	local ligne = Instance.new("UIListLayout")
	ligne.FillDirection = Enum.FillDirection.Horizontal
	ligne.HorizontalAlignment = Enum.HorizontalAlignment.Center
	ligne.SortOrder = Enum.SortOrder.LayoutOrder
	ligne.Padding = UDim.new(0, 10)
	ligne.Parent = rangee

	boutonAide = Instance.new("TextButton")
	boutonAide.Name = "Ouvrir"
	boutonAide.AnchorPoint = Vector2.new(0.5, 0)
	boutonAide.Position = UDim2.new(0.5, 128, 0, 8)
	boutonAide.Size = UDim2.fromOffset(44, 44)
	boutonAide.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
	boutonAide.TextColor3 = BLANC
	boutonAide.Font = Enum.Font.GothamBold
	boutonAide.TextSize = 22
	boutonAide.Text = "?"
	boutonAide.Visible = false
	boutonAide.Selectable = false
	boutonAide.Parent = gui
	arrondir(boutonAide, 22)
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = Accent
	bord.Thickness = 2
	bord.Parent = boutonAide
	boutonAide.Activated:Connect(basculer)
	ContextActionService:BindAction("Aide", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			basculer()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.H, Enum.KeyCode.ButtonL3)

	appareil = AideController.appareil()
	nommer()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return AideController

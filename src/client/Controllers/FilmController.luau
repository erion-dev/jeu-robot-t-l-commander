--!strict
-- La cinématique d'ouverture, jouée sur cet écran seulement : le joueur, télécommande en main dans le hangar éteint, réveille son
-- robot. Le scénario (caméra, robot, lumières, instants) est dans shared/Film/Ouverture ; ici on le montre, on attend les appuis du
-- joueur, puis on remet tout comme avant. Elle passe à l'arrivée dans le jeu, sauf si les réglages disent non.

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Assets = require(Shared.Assets)
local Fiche = require(Shared.Film.TelecommandeFiche)
local Liste = require(Shared.Cartes.Liste)
local Ouverture = require(Shared.Film.Ouverture)
local Posture = require(Shared.Film.Posture)
local Couleurs = require(Shared.Robots.Arachnide).Couleurs
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local PreferencesController = require(script.Parent.PreferencesController)
local ReglagesController = require(script.Parent.ReglagesController)
local RobotPieces = require(script.Parent.RobotPieces)

local FilmController = {}

local Accent = Couleurs.Accent
local NOIR = Color3.fromRGB(8, 9, 12)
local BLANC = Color3.new(1, 1, 1)
local STATUE = Color3.fromRGB(87, 92, 107) -- le géant reste dans l'ombre : on voit mieux le robot devant lui
local AVANCE = 0.45 -- un appui donné un peu trop tôt compte
local PASSE = 0.35 -- secondes de fondu quand on passe
local LIMITE = 75 -- secondes : la cinématique ne peut pas durer plus

type Neon = { Part: BasePart, Couleur: Color3, Matiere: Enum.Material, Rangee: number, Dose: number }
type Lampe = { Lumiere: Light, Force: number, Rangee: number }
type Statue = { Objet: Instance, Couleur: Color3 }
type Membre = { Nom: string, Part: BasePart }
type Accessoire = { Part: BasePart, Sur: string, Place: CFrame, Souple: boolean }
type Acteur = { Modele: Model, Gabarit: Posture.Gabarit, Membres: { Membre }, Accessoires: { Accessoire } }
type Morceau = { Part: BasePart, Place: CFrame, Segment: string, Cote: number, Neon: boolean }
type Tele = { Modele: Model, Morceaux: { Morceau }, Ecran: BasePart, Lampe: PointLight, Texte: TextLabel, Barre: Frame, Liaison: TextLabel }
type Vue = {
	Gui: ScreenGui,
	Noir: Frame,
	Haut: Frame,
	Bas: Frame,
	Invite: Frame,
	Touche: TextLabel,
	Action: TextLabel,
	Anneau: UIStroke,
	Titre: CanvasGroup,
	Lettres: TextLabel,
	Grandeur: UIScale,
	Trait: Frame,
	Reflet: UIGradient,
}

local joueur = Players.LocalPlayer
local enCours = false

local function mele(a: number, b: number, x: number): number
	return a + (b - a) * x
end

---- Ce qu'on voit par-dessus l'image.

local function cadre(parent: Instance, couleur: Color3): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = couleur
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function texte(parent: Instance, contenu: string, police: Enum.Font, taille: number, couleur: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = police
	t.Text = contenu
	t.TextSize = taille
	t.TextColor3 = couleur
	t.Parent = parent
	return t
end

local function interface(passer: () -> ()): Vue
	local gui = Instance.new("ScreenGui")
	gui.Name = "Film"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	local haut, bas = cadre(gui, Color3.new()), cadre(gui, Color3.new())
	bas.AnchorPoint = Vector2.new(0, 1)
	bas.Position = UDim2.fromScale(0, 1)
	bas.ZIndex, haut.ZIndex = 2, 2

	-- Titre.
	local groupe = Instance.new("CanvasGroup")
	groupe.AnchorPoint = Vector2.new(0.5, 0.5)
	groupe.Position = UDim2.fromScale(0.5, 0.25)
	groupe.Size = UDim2.fromScale(1, 0.34)
	groupe.BackgroundTransparency = 1
	groupe.GroupTransparency = 1
	groupe.ZIndex = 3
	groupe.Parent = gui
	local lettres = texte(groupe, "MECHA ROBOTNICS", Enum.Font.GothamBlack, 40, BLANC)
	lettres.AnchorPoint = Vector2.new(0.5, 0.5)
	lettres.Position = UDim2.fromScale(0.5, 0.42)
	lettres.Size = UDim2.fromScale(0.62, 0.44) -- il entre plus grand, sans être coupé
	lettres.TextScaled = true
	local grandeur = Instance.new("UIScale")
	grandeur.Parent = lettres
	local reflet = Instance.new("UIGradient") -- un éclat orange traverse les lettres
	reflet.Rotation = 18
	reflet.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, BLANC),
		ColorSequenceKeypoint.new(0.42, BLANC),
		ColorSequenceKeypoint.new(0.5, Accent),
		ColorSequenceKeypoint.new(0.58, BLANC),
		ColorSequenceKeypoint.new(1, BLANC),
	})
	reflet.Parent = lettres
	local trait = cadre(groupe, Accent)
	trait.AnchorPoint = Vector2.new(0.5, 0.5)
	trait.Position = UDim2.fromScale(0.5, 0.68)

	-- Ce qu'il faut faire : la touche dans un cadre, l'action à côté.
	local invite = Instance.new("Frame")
	invite.AnchorPoint = Vector2.new(0.5, 0.5)
	invite.Position = UDim2.fromScale(0.5, 0.77)
	invite.AutomaticSize = Enum.AutomaticSize.X
	invite.Size = UDim2.fromOffset(0, 54)
	invite.BackgroundTransparency = 1
	invite.Visible = false
	invite.ZIndex = 3
	invite.Parent = gui
	local file = Instance.new("UIListLayout")
	file.FillDirection = Enum.FillDirection.Horizontal
	file.VerticalAlignment = Enum.VerticalAlignment.Center
	file.SortOrder = Enum.SortOrder.LayoutOrder
	file.Padding = UDim.new(0, 16)
	file.Parent = invite
	local touche = texte(invite, "", Enum.Font.GothamBlack, 20, NOIR)
	touche.BackgroundTransparency = 0
	touche.BackgroundColor3 = Accent
	touche.AutomaticSize = Enum.AutomaticSize.X
	touche.Size = UDim2.fromOffset(46, 46)
	touche.LayoutOrder = 1
	local marge = Instance.new("UIPadding")
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
	marge.Parent = touche
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(0, 10)
	coin.Parent = touche
	local anneau = Instance.new("UIStroke")
	anneau.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	anneau.Color = Accent
	anneau.Parent = touche
	local action = texte(invite, "", Enum.Font.GothamBlack, 30, BLANC)
	action.AutomaticSize = Enum.AutomaticSize.X
	action.Size = UDim2.fromOffset(0, 46)
	action.LayoutOrder = 2
	local bord = Instance.new("UIStroke")
	bord.Color = NOIR
	bord.Thickness = 2
	bord.Transparency = 0.4
	bord.Parent = action

	local noir = cadre(gui, Color3.new())
	noir.Size = UDim2.fromScale(1, 1)
	noir.ZIndex = 4

	local bouton = Instance.new("TextButton")
	bouton.AnchorPoint = Vector2.new(1, 0)
	bouton.Position = UDim2.new(1, -18, 0, 18)
	bouton.AutomaticSize = Enum.AutomaticSize.X
	bouton.Size = UDim2.fromOffset(96, 38)
	bouton.BackgroundColor3 = NOIR
	bouton.BackgroundTransparency = 0.35
	bouton.Font = Enum.Font.GothamBold
	bouton.TextSize = 14
	bouton.TextColor3 = BLANC
	bouton.Text = if PreferencesController.appareil() == "Manette" then "PASSER (B)" else "PASSER"
	bouton.Selectable = false
	bouton.ZIndex = 5
	coin:Clone().Parent = bouton
	marge:Clone().Parent = bouton
	bouton.Activated:Connect(function()
		passer()
	end)
	bouton.Parent = gui
	gui.Parent = joueur:WaitForChild("PlayerGui")
	return {
		Gui = gui, Noir = noir, Haut = haut, Bas = bas, Invite = invite, Touche = touche, Action = action, Anneau = anneau,
		Titre = groupe, Lettres = lettres, Grandeur = grandeur, Trait = trait, Reflet = reflet,
	}
end

-- Ce qu'on montre au joueur pour cette pause, selon l'appareil qu'il utilise.
local function commande(touche: string): string
	local appareil = PreferencesController.appareil()
	if appareil == "Tactile" then
		return "TOUCHE L'ÉCRAN"
	elseif touche == "Avancer" then
		return if appareil == "Manette" then "STICK HAUT" else PreferencesController.nomDe("W")
	end
	local t = PreferencesController.touche(touche)
	return if t == "" then "CLIC" else PreferencesController.nomDe(t):upper()
end

---- Le personnage.

local function articulation(porteur: BasePart, porte: BasePart, attache: string): Posture.Lien?
	local a, b = porteur:FindFirstChild(attache), porte:FindFirstChild(attache)
	if a and b and a:IsA("Attachment") and b:IsA("Attachment") then
		return { Parent = porteur.Name, Dans = a.Position, Ici = b.Position }
	end
	for _, m in porte:GetChildren() do
		if m:IsA("Motor6D") and m.Part0 == porteur and m.Part1 == porte then
			return { Parent = porteur.Name, Dans = m.C0.Position, Ici = m.C1.Position }
		end
	end
	return nil
end

local function mesurer(personnage: Model): Posture.Gabarit?
	if personnage:FindFirstChild("Torso") then
		return Posture.R6
	end
	local liens: { [string]: Posture.Lien } = {}
	for _, x in Posture.Chaine do
		local porte, porteur = personnage:FindFirstChild(x[1]), personnage:FindFirstChild(x[2])
		if not (porte and porteur and porte:IsA("BasePart") and porteur:IsA("BasePart")) then
			return nil
		end
		local lien = articulation(porteur, porte, x[3])
		if not lien then
			return nil
		end
		liens[x[1]] = lien
	end
	local pied = personnage:FindFirstChild("LeftFoot")
	return if pied and pied:IsA("BasePart") then Posture.gabarit(liens, pied.Size.Y / 2) else nil
end

-- Double du personnage du joueur, sans articulations : on place chaque morceau nous-mêmes. nil : personnage inconnu.
local function doubler(): Acteur?
	local personnage = joueur.Character
	local gabarit = if personnage then mesurer(personnage) else nil
	if not (personnage and gabarit) then
		return nil
	end
	local avant = personnage.Archivable
	personnage.Archivable = true
	local double = personnage:Clone()
	personnage.Archivable = avant
	double.Name = "Pilote"
	local h = double:FindFirstChildOfClass("Humanoid")
	if h then -- gardé pour les vêtements
		h.RequiresNeck = false
		h.BreakJointsOnDeath = false
		h.EvaluateStateMachine = false
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local accessoires: { Accessoire } = {}
	for _, a in double:GetChildren() do
		local anse = if a:IsA("Accoutrement") then a:FindFirstChild("Handle") else nil
		if anse and anse:IsA("BasePart") then
			local sur: BasePart? = nil
			for _, w in anse:GetChildren() do
				if w:IsA("Weld") or w:IsA("WeldConstraint") or w:IsA("Motor6D") then
					local autre = if w.Part0 == anse then w.Part1 else w.Part0
					if autre and autre.Parent == double then
						sur = autre
					end
				end
			end
			if sur then
				table.insert(accessoires, {
					Part = anse,
					Sur = sur.Name,
					Place = sur.CFrame:ToObjectSpace(anse.CFrame),
					Souple = anse:FindFirstChildWhichIsA("WrapLayer") ~= nil,
				})
			else
				a:Destroy()
			end
		elseif a:IsA("Tool") then
			a:Destroy()
		end
	end
	local membres: { Membre } = {}
	for _, d in double:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") or d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.LocalTransparencyModifier = 0
			if d.Parent == double and d.Name ~= "HumanoidRootPart" then
				table.insert(membres, { Nom = d.Name, Part = d })
			end
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
	double.PrimaryPart = nil
	return { Modele = double, Gabarit = gabarit, Membres = membres, Accessoires = accessoires }
end

-- La tête ne gêne pas quand on regarde par ses yeux.
local function montrerTete(a: Acteur, oui: boolean)
	local voile = if oui then 0 else 1
	for _, x in a.Accessoires do
		if not x.Souple then
			x.Part.LocalTransparencyModifier = voile
		end
	end
	for _, m in a.Membres do
		if m.Nom == "Head" then
			m.Part.LocalTransparencyModifier = voile
			for _, d in m.Part:GetChildren() do
				if d:IsA("Decal") then
					d.LocalTransparencyModifier = voile
				end
			end
		end
	end
end

---- La télécommande.

local function prendre(k: number): Tele?
	local source = ReplicatedStorage:WaitForChild("ModelesRobots"):WaitForChild("Telecommande", 6)
	if not source then
		return nil
	end
	local modele = Instance.new("Model")
	modele.Name = "Telecommande"
	local morceaux: { Morceau } = {}
	for _, fiche in Fiche.Pieces do
		local piece = source:WaitForChild(fiche.Nom, 4) :: BasePart?
		if not piece then
			return nil
		end
		if piece:GetAttribute("Texturee") then
			piece:WaitForChild("Surface", 4)
		end
		local place = piece:GetAttribute("Place") :: CFrame
		for _, cote in if fiche.Segment == "Manche" then { 1, -1 } else { 0 } do
			local copie = piece:Clone()
			copie.Size *= k
			copie.Parent = modele
			table.insert(morceaux, { Part = copie, Place = place.Rotation + place.Position * k, Segment = fiche.Segment, Cote = cote, Neon = copie.Material == Enum.Material.Neon })
		end
	end
	-- Écran : la face avant de cette plaque regarde vers le haut de la télécommande.
	local ecran = RobotPieces.forme(modele, Enum.PartType.Block, Vector3.new(Fiche.Ecran.Taille.X * k, Fiche.Ecran.Taille.Y * k, 0.01), Color3.fromRGB(16, 9, 4), Enum.Material.SmoothPlastic)
	local lampe = Instance.new("PointLight")
	lampe.Color = Accent
	lampe.Range = 7
	lampe.Brightness = 0
	lampe.Parent = ecran
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(540, 282)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = ecran
	local fond = cadre(gui, Color3.fromRGB(26, 13, 4))
	fond.Size = UDim2.fromScale(1, 1)
	local nom = texte(fond, "MECHA ROBOTNICS", Enum.Font.GothamBlack, 44, Accent)
	nom.Size = UDim2.new(1, 0, 0, 90)
	local barre = cadre(fond, Accent)
	barre.Position = UDim2.fromOffset(40, 122)
	barre.Size = UDim2.fromOffset(0, 26)
	local contour = cadre(fond, NOIR)
	contour.BackgroundTransparency = 1
	contour.Position = UDim2.fromOffset(34, 116)
	contour.Size = UDim2.fromOffset(472, 38)
	local bord = Instance.new("UIStroke")
	bord.Color = Accent
	bord.Thickness = 3
	bord.Parent = contour
	local liaison = texte(fond, "", Enum.Font.GothamBold, 40, BLANC)
	liaison.Position = UDim2.fromOffset(0, 178)
	liaison.Size = UDim2.new(1, 0, 0, 70)
	return { Modele = modele, Morceaux = morceaux, Ecran = ecran, Lampe = lampe, Texte = nom, Barre = barre, Liaison = liaison }
end

local function tenir(t: Tele, x: Ouverture.Tele, k: number, parts: { BasePart }, places: { CFrame })
	for _, m in t.Morceaux do
		local ici = x.Cadre
		if m.Segment == "Manche" then
			local pousse = if m.Cote > 0 then x.MancheD else x.MancheG
			ici *= CFrame.new(Fiche.Manche.X * m.Cote * k, Fiche.Manche.Y * k, Fiche.Manche.Z * k) * CFrame.Angles(-0.55 * pousse.Y, 0, -0.4 * pousse.X)
		elseif m.Segment == "Bouton" then
			ici *= CFrame.new((Fiche.Bouton - Vector3.new(0, 0.07 * x.Bouton, 0)) * k)
		elseif m.Segment == "Antenne" then
			ici *= CFrame.new((Fiche.Antenne + Vector3.new(0, 0, Fiche.Course * (1 - x.Antenne))) * k)
		end
		table.insert(parts, m.Part)
		table.insert(places, ici * m.Place)
		if m.Neon then
			local allume = x.Ecran > 0
			m.Part.Material = if allume then Enum.Material.Neon else Enum.Material.SmoothPlastic
			m.Part.Color = if allume then Accent else Accent:Lerp(NOIR, 0.55)
		end
	end
	table.insert(parts, t.Ecran)
	table.insert(places, x.Cadre * CFrame.new(Fiche.Ecran.Place * k) * CFrame.fromMatrix(Vector3.zero, -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis))
	t.Texte.TextTransparency = if x.Ecran > 0.02 then 0 else 1
	t.Barre.Size = UDim2.fromOffset(460 * math.clamp(x.Ecran * 1.15, 0, 1), 26)
	t.Liaison.Text = if x.Ecran <= 0.02 then "" elseif x.Ecran < 0.9 then "RECHERCHE…" else "ROBOT CONNECTÉ"
	t.Lampe.Brightness = 1.1 * x.Ecran
end

---- Le hangar.

local function rangee(z: number): number
	return math.clamp(math.floor((56 - z) / 22.4), 0, Ouverture.Rangees - 1) + 1
end

-- Tout ce qu'on va éteindre puis rallumer, avec son état d'origine.
local function inventaire(decor: Instance): ({ Neon }, { Lampe }, { Statue })
	local neons: { Neon }, lampes: { Lampe }, statues: { Statue } = {}, {}, {}
	for _, p in decor:GetChildren() do
		if p:IsA("BasePart") then
			local geant = p:GetAttribute("Geant") == true
			local lumiere = p:FindFirstChildWhichIsA("Light")
			local place = p.Position
			if lumiere then
				-- La lampe basse, sous le géant, éclaire le robot endormi.
				table.insert(lampes, { Lumiere = lumiere, Force = lumiere.Brightness, Rangee = if place.Y < 5 then 0 else rangee(place.Z) })
			elseif p.Material == Enum.Material.Neon then
				table.insert(neons, { Part = p, Couleur = p.Color, Matiere = p.Material, Rangee = if geant then 3 else rangee(place.Z), Dose = if geant then 0.25 else 1 })
			elseif geant then
				local surface = p:FindFirstChildOfClass("SurfaceAppearance")
				if surface then
					table.insert(statues, { Objet = surface, Couleur = surface.Color })
				else
					table.insert(statues, { Objet = p, Couleur = p.Color })
				end
			end
		end
	end
	return neons, lampes, statues
end

local function teinter(statues: { Statue }, k: Color3?)
	for _, s in statues do
		local c = s.Couleur
		local objet: any = s.Objet
		objet.Color = if k then Color3.new(c.R * k.R, c.G * k.G, c.B * k.B) else c
	end
end

local function projecteurs(dossier: Folder): { { Part: BasePart, Lumiere: Light, Force: number } }
	local liste = {}
	for _, l in Ouverture.Lampes do
		local p = RobotPieces.forme(dossier, Enum.PartType.Block, Vector3.one * 0.2, BLANC, Enum.Material.SmoothPlastic)
		p.Transparency = 1
		p.CFrame = CFrame.new(l.Place)
		local lumiere: Light
		if l.Vers then
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Angle = l.Angle or 60
			spot.Range = math.min(l.Portee, 60)
			p.CFrame = CFrame.lookAt(l.Place, l.Vers)
			lumiere = spot
		else
			local point = Instance.new("PointLight")
			point.Range = math.min(l.Portee, 60)
			lumiere = point
		end
		lumiere.Color = l.Couleur
		lumiere.Brightness = 0
		lumiere.Shadows = l.Nom == "Douche" or l.Nom == "Face"
		lumiere.Parent = p
		table.insert(liste, { Part = p, Lumiere = lumiere, Force = l.Force })
	end
	return liste
end

---- Le film.

-- Tous les personnages disparaissent, le temps du film ; le double du joueur les remplace.
local function cacher(oui: boolean)
	for _, j in Players:GetPlayers() do
		local p = j.Character
		if p then
			for _, d in p:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = if oui then 1 else 0
				end
			end
		end
	end
end

-- `apres` : garde ce qu'il faudra remettre comme avant, même si le film s'arrête sur une erreur.
local function lancer(decor: Folder, vue: Vue, apres: (() -> ()) -> (), veutPasser: () -> boolean)
	local passe = false
	local function saute(): boolean
		passe = passe or veutPasser()
		return passe
	end
	PreferencesController.bloquer("Film", true)
	apres(function()
		PreferencesController.bloquer("Film", false)
	end)
	local eteints: { ScreenGui } = {}
	for _, g in joueur:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g ~= vue.Gui and g.Name ~= "TouchGui" and g.Enabled then
			g.Enabled = false
			table.insert(eteints, g)
		end
	end
	apres(function()
		for _, g in eteints do
			g.Enabled = true
		end
	end)
	local tactile = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	apres(function()
		GuiService.TouchControlsEnabled = tactile
	end)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	apres(function()
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	end)
	local noms: { { H: Humanoid, Nom: number, Vie: number } } = {}
	for _, j in Players:GetPlayers() do
		local h = j.Character and j.Character:FindFirstChildOfClass("Humanoid")
		if h then
			table.insert(noms, { H = h, Nom = h.NameDisplayDistance, Vie = h.HealthDisplayDistance })
			h.NameDisplayDistance, h.HealthDisplayDistance = 0, 0
		end
	end
	apres(function()
		for _, x in noms do
			x.H.NameDisplayDistance, x.H.HealthDisplayDistance = x.Nom, x.Vie
		end
	end)
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if racine then
		racine.Anchored = true
		apres(function()
			racine.Anchored = false
		end)
	end

	-- Les acteurs et le plateau.
	local dossier = Instance.new("Folder")
	dossier.Name = "Film"
	local depart = Ouverture.image(0, 0)
	local robot = Instance.new("Model")
	robot.Name = "RobotFilm"
	robot:SetAttribute("Robot", "Arachnide")
	robot:SetAttribute("Carte", Liste.Accueil)
	robot:SetAttribute("Film", true)
	local corps = RobotPieces.forme(robot, Enum.PartType.Block, Vector3.one, BLANC, Enum.Material.SmoothPlastic)
	corps.Name = "Racine"
	corps.Transparency = 1
	corps.CFrame = depart.Robot.Cadre
	apres(function()
		AnimationController.film(robot, nil)
		robot:Destroy()
		dossier:Destroy()
	end)

	local function pose(i: Ouverture.Image, t: number): AnimationController.Film
		local r = i.Robot
		return {
			Vitesse = Ouverture.vitesse(t), Penche = r.Penche, Baisse = r.Baisse, Tete = r.Tete, Bras = r.Bras, Ouverture = r.Ouverture,
			Lumiere = r.Lumiere, Canon = r.Canon, Charge = r.Charge, Lacet = math.pi, Site = r.Site,
		}
	end
	AnimationController.film(robot, pose(depart, 0))
	robot.Parent = workspace:WaitForChild("Robots")

	local personnage = joueur.Character
	local attente = os.clock()
	while personnage and not joueur:HasAppearanceLoaded() and os.clock() - attente < 4 and not saute() do
		task.wait()
	end
	local acteur = doubler()
	local k = if acteur then Posture.echelle(acteur.Gabarit) else 1
	local tele = prendre(k)
	if acteur then
		acteur.Modele.Parent = dossier
	end
	if tele then
		tele.Modele.Parent = dossier
	end
	local neons, lampes, statues = inventaire(decor)
	local spots = projecteurs(dossier)
	dossier.Parent = workspace
	local net = Instance.new("DepthOfFieldEffect")
	net.Name = "FilmNet"
	net.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FilmCouleurs"
	grade.Contrast, grade.Saturation = 0.12, 0.06
	grade.Parent = Lighting
	local eclair = Instance.new("ColorCorrectionEffect") -- éclat blanc de l'atterrissage
	eclair.Name = "FilmEclair"
	eclair.Parent = Lighting
	apres(function()
		net:Destroy()
		grade:Destroy()
		eclair:Destroy()
		teinter(statues, nil)
		for _, n in neons do
			n.Part.Color, n.Part.Material = n.Couleur, n.Matiere
		end
		for _, l in lampes do
			l.Lumiere.Brightness = l.Force
			l.Lumiere.Enabled = true
		end
		DecorController.eclairer()
	end)
	teinter(statues, STATUE)

	-- Sons prêts, robot monté : pas plus de quelques secondes d'écran noir.
	local prets = false
	task.spawn(function()
		local sons: { Instance } = {}
		for _, nom in { "FilmNuit", "FilmReveil", "FilmLampe", "FilmMoteur", "FilmTitre", "FilmTension", "Ecrase", "Dash", "Turbo" } do
			local s = Instance.new("Sound")
			s.SoundId = `rbxassetid://{(Assets.Sons :: any)[nom]}`
			table.insert(sons, s)
		end
		if tele then
			table.insert(sons, tele.Modele)
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, sons)
		prets = true
	end)
	while os.clock() - attente < 8 and not (prets and AnimationController.monte(robot)) and not saute() do
		task.wait()
	end

	-- Appuis : n'importe quelle touche naturelle fait avancer l'histoire.
	local appui = -math.huge
	local liens: { RBXScriptConnection } = {}
	local function appuyer()
		appui = os.clock()
	end
	local TOUCHES = { Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.W, Enum.KeyCode.Z, Enum.KeyCode.Up, Enum.KeyCode.E, Enum.KeyCode.F, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonX }
	table.insert(liens, UserInputService.InputBegan:Connect(function(objet, pris)
		local souris = objet.UserInputType == Enum.UserInputType.MouseButton1 or objet.UserInputType == Enum.UserInputType.Touch
		local choisie = PreferencesController.touche("Sauter")
		if (souris and not pris) or table.find(TOUCHES, objet.KeyCode) or (choisie ~= "" and objet.KeyCode.Name == choisie) then
			appuyer()
		end
	end))
	table.insert(liens, UserInputService.InputChanged:Connect(function(objet)
		if objet.KeyCode == Enum.KeyCode.Thumbstick1 and objet.Position.Y > 0.6 then
			appuyer()
		end
	end))
	ContextActionService:BindActionAtPriority("FilmPasser", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			passe = true
		end
		return Enum.ContextActionResult.Sink
	end, false, 4000, Enum.KeyCode.ButtonB)
	apres(function()
		ContextActionService:UnbindAction("FilmPasser")
		for _, l in liens do
			l:Disconnect()
		end
	end)

	local secousse = 0
	local function trembler(force: number)
		secousse = math.max(secousse, force * PreferencesController.valeurs().Secousses / 100)
	end
	local function jouerSon(nom: string, force: number?, hauteur: number?)
		local id = (Assets.Sons :: any)[nom]
		if id == 0 then
			return
		end
		local s = Instance.new("Sound")
		s.SoundId = `rbxassetid://{id}`
		s.Volume = force or 0.7
		s.PlaybackSpeed = hauteur or 1
		s.SoundGroup = PreferencesController.sons()
		s.Parent = vue.Gui
		s:Play()
	end

	-- La musique tourne en boucle : elle attend le joueur, et ralentit avec l'image.
	local musique = Instance.new("Sound")
	musique.Name = "Musique"
	musique.SoundId = `rbxassetid://{Assets.Sons.FilmTension}`
	musique.Looped = true
	musique.Volume = 0
	musique.SoundGroup = PreferencesController.sons()
	musique.Parent = vue.Gui

	local image = depart
	local titreA: number? = nil
	local eclat = 0
	local actions: { [string]: (number) -> () } = {
		Nuit = function()
			jouerSon("FilmNuit", 0.9)
		end,
		Clic = function()
			jouerSon("Marque", 0.6, 0.8)
			trembler(0.08)
		end,
		Antenne = function()
			jouerSon("Lame", 0.2, 1.9)
		end,
		Signal = function()
			local x = image.Tele.Cadre
			EffetsController.signal(x * ((Fiche.Antenne + Vector3.new(0, 0, -1.4)) * k), x.LookVector)
		end,
		Lampes = function(n)
			jouerSon("FilmLampe", 0.55 + 0.07 * n, 1.08 - 0.05 * n)
			trembler(0.14)
		end,
		Reveil = function()
			jouerSon("FilmReveil", 0.6)
		end,
		Pince = function()
			jouerSon("Impact", 0.3, 1.5)
		end,
		Oeil = function()
			jouerSon("Charge", 0.4, 0.8)
		end,
		Leve = function()
			jouerSon("FilmMoteur", 0.35)
			trembler(0.2)
		end,
		Pied = function()
			jouerSon("Ecrase", 0.35, 1.2)
			trembler(0.35)
		end,
		Pas = function()
			jouerSon("Impact", 0.22, 0.6 + 0.1 * math.random())
			trembler(0.16)
		end,
		Manche = function()
			jouerSon("Marque", 0.4, 0.6)
		end,
		Elan = function()
			jouerSon("Dash", 0.7)
			trembler(0.35)
		end,
		Saut = function()
			EffetsController.doubleSaut(image.Robot.Cadre.Position - Vector3.new(0, 3, 0))
			jouerSon("Dash", 0.6, 0.7)
			trembler(0.4)
		end,
		Impact = function()
			jouerSon("Ecrase", 1, 0.8)
			trembler(1.5)
			eclat = 1
		end,
		Titre = function()
			jouerSon("FilmTitre", 0.9)
			titreA = os.clock()
			trembler(0.25)
		end,
	}

	local camera = workspace.CurrentCamera :: Camera
	apres(function()
		camera.CameraType = Enum.CameraType.Custom
		local ici = joueur.Character
		local h = if ici then ici:FindFirstChildOfClass("Humanoid") else nil
		if h then
			camera.CameraSubject = h
		end
		camera.FieldOfView = PreferencesController.valeurs().Champ
		cacher(false)
	end)
	local ambiance = DecorController.carte().Ambiance
	local t, veille, pause, evenement = 0, 0, 1, 1
	local attendu, fondu = 0, 0
	local rangees: { number } = {}
	local debut = os.clock()
	local fini = false

	local function avancer(dt: number)
		local maintenant = os.clock()
		dt = math.min(dt, 0.1)
		local p = Ouverture.Pauses[pause]
		local rythme, invite = 1, false
		if p and t >= p.A then
			attendu += dt
			if maintenant - appui < AVANCE or attendu > p.Attente then
				pause += 1
				attendu, appui = 0, -math.huge
			else
				rythme, invite = p.Rythme, true
			end
		end
		veille += dt * (1 - rythme)
		t = math.min(t + dt * rythme, Ouverture.Duree)
		if p and rythme == 1 and t > p.A and pause == table.find(Ouverture.Pauses, p) then
			t = p.A -- jamais au-delà d'une pause d'un seul bond
		end
		image = Ouverture.image(t, veille, k)
		local i = image

		-- Robot, personnage et télécommande.
		corps.CFrame = i.Robot.Cadre
		AnimationController.film(robot, pose(i, t))
		local parts: { BasePart }, places: { CFrame } = {}, {}
		if acteur then
			local q = i.Pilote
			local poses = Posture.poser(acteur.Gabarit, q.Cadre, {
				Baisse = q.Baisse * k, Penche = q.Penche, Tour = q.Tour, Site = q.Site, Lacet = q.Lacet, Ecart = q.Ecart * k,
				MainG = i.Tele.MainG, MainD = i.Tele.MainD,
			})
			for _, m in acteur.Membres do
				local ici = poses[m.Nom]
				if ici then
					table.insert(parts, m.Part)
					table.insert(places, ici)
				end
			end
			for _, x in acteur.Accessoires do
				local ici = poses[x.Sur]
				if ici then
					table.insert(parts, x.Part)
					table.insert(places, ici * x.Place)
				end
			end
			montrerTete(acteur, q.Tete)
		end
		if tele then
			tenir(tele, i.Tele, k, parts, places)
		end
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		cacher(true)

		-- Lumières.
		for n, x in spots do
			x.Lumiere.Brightness = x.Force * i.Lampes[n]
			x.Lumiere.Enabled = i.Lampes[n] > 0.02
			if Ouverture.Lampes[n].Nom == "Poursuite" then
				x.Part.CFrame = CFrame.new(i.Suit)
			end
		end
		local change = false
		for n, x in i.Rangees do
			change = change or rangees[n] ~= x
		end
		if change then
			rangees = i.Rangees
			for _, n in neons do
				local x = rangees[n.Rangee] * n.Dose
				n.Part.Color = NOIR:Lerp(n.Couleur, x)
				n.Part.Material = if x > 0.05 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
			for _, l in lampes do
				local x = if l.Rangee == 0 then 1 else rangees[l.Rangee]
				l.Lumiere.Brightness = l.Force * x
				l.Lumiere.Enabled = x > 0
			end
		end
		Lighting.ClockTime = 0
		Lighting.Brightness = mele(0.35, 1.1, i.Jour)
		Lighting.Ambient = Color3.fromRGB(22, 26, 40):Lerp(ambiance.Ambiant, 0.6 * i.Jour)
		Lighting.OutdoorAmbient = Color3.fromRGB(26, 31, 48):Lerp(ambiance.Dehors, 0.5 * i.Jour)
		Lighting.ExposureCompensation = ambiance.Exposition + 0.1
		net.FocusDistance = i.Net
		net.InFocusRadius = i.Net * 0.4
		net.FarIntensity, net.NearIntensity = i.Flou, i.Flou * 0.5
		net.Enabled = i.Flou > 0.02
		eclat *= math.exp(-9 * dt)
		eclair.Brightness = 0.22 * eclat

		musique.Volume = 0.85 * i.Musique
		musique.PlaybackSpeed += ((if rythme > 0 and rythme < 1 then 0.55 else 1) - musique.PlaybackSpeed) * (1 - math.exp(-9 * dt))
		if (i.Musique > 0) ~= musique.IsPlaying then
			if i.Musique > 0 then
				musique:Play()
			else
				musique:Stop()
			end
		end

		-- Image, titre et invitation.
		fondu = if saute() then fondu + dt / PASSE else 0
		vue.Noir.BackgroundTransparency = 1 - math.max(i.Noir, math.min(fondu, 1))
		local bande = UDim2.fromScale(1, 0.105 * i.Bandes)
		vue.Haut.Size, vue.Bas.Size = bande, bande
		vue.Invite.Visible = invite
		if invite and p then
			vue.Touche.Text = commande(p.Touche)
			vue.Action.Text = p.Texte
			local bat = (maintenant * 1.4) % 1
			vue.Anneau.Thickness = 1 + 9 * bat
			vue.Anneau.Transparency = bat
		end
		local quand = titreA
		if quand then
			local u = maintenant - quand
			local entre = 1 - (1 - math.clamp(u / 0.5, 0, 1)) ^ 3
			vue.Titre.GroupTransparency = 1 - math.clamp(u / 0.22, 0, 1)
			vue.Grandeur.Scale = mele(1.35, 0.98, entre) + 0.008 * u
			vue.Trait.Size = UDim2.new(0.38 * entre, 0, 0, 4)
			vue.Reflet.Offset = Vector2.new(mele(-1, 1, math.clamp((u - 0.35) / 1.3, 0, 1)), 0)
		end

		while evenement <= #Ouverture.Evenements and t >= Ouverture.Evenements[evenement].A do
			local e = Ouverture.Evenements[evenement]
			evenement += 1
			local faire = actions[e.Nom]
			if faire and not passe then
				faire(e.N or 1)
			end
		end
		if fondu >= 1 or t >= Ouverture.Duree or maintenant - debut > LIMITE or joueur:GetAttribute("Carte") ~= Liste.Accueil then
			fini = true
		end
	end

	local function garder(faire: (number) -> ())
		return function(dt: number)
			if fini then
				return
			end
			local ok, erreur = pcall(faire, dt)
			if not ok then
				warn(`[FilmController] {erreur}`)
				fini = true
			end
		end
	end
	-- Avant AnimationController, qui place le robot ; la caméra en dernier, pour que rien ne la change ensuite.
	RunService:BindToRenderStep("FilmScene", Enum.RenderPriority.Camera.Value, garder(avancer))
	RunService:BindToRenderStep("FilmCamera", Enum.RenderPriority.Last.Value, garder(function(dt)
		secousse = math.max(0, secousse - dt * (1 + secousse * 2.2))
		local f = secousse * secousse * 0.3 + secousse * 0.12
		local s = os.clock() * 31
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = image.Camera
			* CFrame.new(math.noise(s, 0.5) * f, math.noise(0.5, s) * f, 0)
			* CFrame.Angles(math.noise(s, s) * f * 0.03, math.noise(s, 7) * f * 0.03, math.noise(7, s) * f * 0.06)
		camera.Focus = image.Camera * CFrame.new(0, 0, -image.Net)
		camera.FieldOfView = image.Champ
	end))
	apres(function()
		RunService:UnbindFromRenderStep("FilmScene")
		RunService:UnbindFromRenderStep("FilmCamera")
	end)

	while not fini do
		task.wait()
	end
end

-- Joue la cinématique et attend sa fin.
function FilmController.jouer(decor: Folder)
	if enCours then
		return
	end
	enCours = true
	local passe = false
	local vue = interface(function()
		passe = true
	end)
	local retours: { () -> () } = {}
	local ok, erreur = pcall(lancer, decor, vue, function(faire: () -> ())
		table.insert(retours, faire)
	end, function()
		return passe
	end)
	if not ok then
		warn(`[FilmController] {erreur}`)
	end
	-- Écran noir : on range tout, du dernier changement au premier.
	vue.Noir.BackgroundTransparency = 0
	vue.Invite.Visible, vue.Titre.Visible = false, false
	for n = #retours, 1, -1 do
		local range, pourquoi = pcall(retours[n])
		if not range then
			warn(`[FilmController] {pourquoi}`)
		end
	end
	enCours = false
	task.spawn(function()
		local fin = os.clock()
		while os.clock() - fin < 0.6 do
			vue.Noir.BackgroundTransparency = (os.clock() - fin) / 0.6
			vue.Haut.BackgroundTransparency, vue.Bas.BackgroundTransparency = vue.Noir.BackgroundTransparency, vue.Noir.BackgroundTransparency
			for _, s in vue.Gui:GetChildren() do
				if s:IsA("Sound") then
					s.Volume *= 0.9
				end
			end
			RunService.RenderStepped:Wait()
		end
		vue.Gui:Destroy()
	end)
end

function FilmController.demarrer()
	DecorController.surArrivee(function(decor)
		-- Les réglages gardés disent si le joueur en veut.
		local debut = os.clock()
		while not PreferencesController.recues() and os.clock() - debut < 3 do
			task.wait()
		end
		if PreferencesController.valeurs().Film then
			FilmController.jouer(decor)
		end
	end)
	ReglagesController.surFilm(function()
		local decor = DecorController.dossier()
		if decor and not DecorController.arene() then
			FilmController.jouer(decor)
		end
	end)
end

return FilmController

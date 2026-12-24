--!strict
-- L'écran de chargement : fond sombre, nom du lieu, barre orange. Rangé dans ReplicatedFirst : il se montre avant que le reste du jeu
-- n'arrive, donc il ne dépend de rien d'autre et porte ses propres couleurs (celles de Habillage).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ecran = {}

local NOIR, FOND = Color3.fromRGB(12, 13, 16), Color3.fromRGB(26, 29, 36)
local BLANC, PALE, ACCENT = Color3.new(1, 1, 1), Color3.fromRGB(170, 180, 196), Color3.fromRGB(255, 122, 24)
local MACHINE = Font.new("rbxassetid://12187375422", Enum.FontWeight.Bold)
local FINE = Font.new("rbxassetid://12187372847", Enum.FontWeight.SemiBold)
local LONG = 420 -- largeur de la barre
local VITESSE = 7 -- la barre rattrape doucement la vraie valeur

local gui: ScreenGui?
local mots: CanvasGroup
local titre: TextLabel
local sousTitre: TextLabel
local plein: Frame
local compte: TextLabel
local fond: Frame
local but, vu = 0, 0
local numero = 0 -- montrer ou cacher annule ce qui était prévu avant
local montre = false

local function texte(corps: number, police: Font, y: number, couleur: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.new(0.5, 0, 0.5, y)
	t.Size = UDim2.new(1, 0, 0, corps + 6)
	t.FontFace = police
	t.TextSize = corps
	t.TextScaled = true
	t.TextColor3 = couleur
	t.Text = ""
	local limite = Instance.new("UITextSizeConstraint")
	limite.MaxTextSize = corps
	limite.Parent = t
	t.Parent = mots
	return t
end

local function bande(parent: Instance, taille: UDim2, couleur: Color3): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = couleur
	f.Size = taille
	f.Parent = parent
	return f
end

local function construire(): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = "Chargement"
	g.DisplayOrder = 60 -- devant tout, même une scène filmée
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.Enabled = false
	fond = bande(g, UDim2.fromScale(1, 1), BLANC)
	fond.Active = true
	local degrade = Instance.new("UIGradient")
	degrade.Rotation = 90
	degrade.Color = ColorSequence.new(FOND, NOIR)
	degrade.Parent = fond
	mots = Instance.new("CanvasGroup")
	mots.AnchorPoint = Vector2.new(0.5, 0.5)
	mots.Position = UDim2.fromScale(0.5, 0.5)
	mots.Size = UDim2.new(0.88, 0, 0, 230)
	mots.BackgroundTransparency = 1
	mots.GroupTransparency = 1
	mots.Parent = g
	titre = texte(68, MACHINE, -56, BLANC)
	sousTitre = texte(24, FINE, 0, PALE)
	local rail = bande(mots, UDim2.new(1, 0, 0, 4), Color3.fromRGB(46, 52, 63))
	rail.AnchorPoint = Vector2.new(0.5, 0.5)
	rail.Position = UDim2.new(0.5, 0, 0.5, 50)
	local largeur = Instance.new("UISizeConstraint")
	largeur.MaxSize = Vector2.new(LONG, 4)
	largeur.Parent = rail
	plein = bande(rail, UDim2.fromScale(0, 1), ACCENT)
	compte = texte(17, MACHINE, 76, PALE)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	RunService.RenderStepped:Connect(function(dt: number)
		if montre and math.abs(but - vu) > 0.001 then
			vu += (but - vu) * (1 - math.exp(-VITESSE * dt))
			plein.Size = UDim2.fromScale(vu, 1)
			compte.Text = `CHARGEMENT  {math.floor(vu * 100 + 0.5)} %`
		end
	end)
	return g
end

local function fondre(objet: Instance, duree: number, buts: { [string]: any })
	TweenService:Create(objet, TweenInfo.new(duree, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), buts):Play()
end

-- Couvre tout. Les mots et la barre n'apparaissent qu'après `delai` secondes : un voyage rapide n'est qu'un clin d'œil.
function Ecran.montrer(nom: string, phrase: string, delai: number)
	local g = gui or construire()
	gui = g
	numero += 1
	local ici = numero
	but, vu = 0, 0
	plein.Size = UDim2.fromScale(0, 1)
	titre.Text, sousTitre.Text, compte.Text = nom, phrase, "CHARGEMENT"
	fond.BackgroundTransparency = 0
	mots.GroupTransparency = 1
	g.Enabled, montre = true, true
	task.delay(delai, function()
		if numero == ici then
			fondre(mots, 0.25, { GroupTransparency = 0 })
		end
	end)
end

-- Où en est le chargement, de 0 à 1. La barre ne recule jamais.
function Ecran.avancer(part: number)
	but = math.max(but, math.clamp(part, 0, 1))
end

function Ecran.cacher(duree: number)
	local g = gui
	if not g or not montre then
		return
	end
	montre = false
	numero += 1
	local ici = numero
	fondre(mots, duree * 0.6, { GroupTransparency = 1 })
	fondre(fond, duree, { BackgroundTransparency = 1 })
	task.delay(duree + 0.05, function()
		if numero == ici then
			g.Enabled = false
		end
	end)
end

function Ecran.montree(): boolean
	return montre
end

return Ecran

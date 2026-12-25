--!strict
-- Effets de ce qui se passe sur les cartes (PiegesController) : barils, lave, tremplins, passages, train, courant qui saute, presses, foudre.
-- Mêmes règles que ceux du combat : petits, fins, un éclat très bref puis une forme nette. Les recettes viennent d'EffetsController.

local TweenService = game:GetService("TweenService")
local Assets = require(game:GetService("ReplicatedStorage").Shared.Assets)
local Appareil = require(script.Parent.Appareil)
local EffetsController = require(script.Parent.EffetsController)
local SonController = require(script.Parent.SonController)
local O = EffetsController.Outils

local EffetsCarte = {}

local HAUT = Vector3.new(0, 1, 0)
local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local ORANGE = Color3.fromRGB(255, 140, 40)
local FEU = Color3.fromRGB(255, 96, 24)
local VIF = Color3.fromRGB(255, 244, 220)
local FOUDRE = Color3.fromRGB(150, 186, 255)
local BLANC = Color3.new(1, 1, 1)

-- La mèche d'un baril : un jet d'étincelles, le temps qu'il saute.
function EffetsCarte.meche(position: Vector3)
	local p = O.support(position + HAUT * 4.6, 0.8)
	O.eclat(p, 4, VIF, 0.12)
	O.eclair(p, 16, 0.3)
	O.etincelles(p, if LEGER then 10 else 24, ORANGE, 40)
	SonController.jouer("Meche", p)
end

-- Un baril explose : un éclair, une boule de feu qui monte, un anneau à la taille du souffle, des bouts de tôle.
function EffetsCarte.baril(position: Vector3, rayon: number)
	local p = O.support(position + HAUT * 2.4, 5)
	O.eclair(p, 48, 0.35)
	O.eclat(p, 24, VIF, 0.1)
	O.eclat(p, 16, ORANGE, 0.3)
	O.feu(p, if LEGER then 5 else 9, 15, 0.9, 20)
	O.anneau(position + HAUT * 0.6, HAUT, rayon * 2, 0.45, ORANGE, "Souffle", true)
	O.etincelles(p, if LEGER then 24 else 64)
	O.braises(p, if LEGER then 12 else 34, FEU)
	O.eclats(position + HAUT * 2, HAUT, if LEGER then 4 else 9)
	O.dome(position + HAUT, rayon * 0.85, FEU, 0.45)
	O.gerbe(position, 10, 1.4, FEU, true)
	O.secousse(position, 1.3)
	SonController.jouer("Baril", p)
	task.delay(0.12, function()
		local fumee = O.volutes(Color3.fromRGB(48, 46, 50), 13, true)
		fumee.Vie = { 1.6, 2.8 }
		fumee.Vitesse = { 6, 15 }
		O.emetteur(p, fumee):Emit(if LEGER then 4 else 9)
	end)
	local param = RaycastParams.new()
	param.FilterType = Enum.RaycastFilterType.Include
	param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
	local touche = workspace:Raycast(position + HAUT * 2, -HAUT * 8, param)
	if touche then
		O.cratere(touche.Position, touche.Normal, 6.5, touche.Instance :: BasePart)
	end
end

-- Lancé par un tremplin : l'anneau se détend, un jet d'air le suit.
function EffetsCarte.tremplin(position: Vector3, couleur: Color3)
	local p = O.support(position + HAUT * 0.6, 1.6)
	O.eclair(p, 26, 0.25, couleur)
	O.eclat(p, 8, couleur, 0.14)
	for i, part in { 1, 0.66 } do
		task.delay((i - 1) * 0.08, function()
			O.anneau(position + HAUT * (0.5 + (i - 1) * 3), HAUT, 17 * part, 0.4, couleur, "Souffle")
		end)
	end
	O.colonne(position, 26, 7, couleur, 0.45)
	SonController.jouer("Tremplin", p)
end

export type Brulure = { Support: BasePart, Jets: { ParticleEmitter }, Son: SonController.Boucle, Lampe: PointLight }
-- Ce robot a les pattes dans la lave : flammes, gouttes de métal et fumée, tant que ça dure.
function EffetsCarte.brulure(): Brulure
	local p = O.support(Vector3.zero, math.huge)
	p.Size = Vector3.new(6, 0.2, 6)
	local jets = {
		O.emetteur(p, { Texture = "Feu", Anime = true, Couleur = ColorSequence.new(VIF, FEU), Taille = { 1.6, 2.6, 1.4 }, Transparence = { 0.1, 0.3, 1 }, Vie = { 0.35, 0.6 }, Vitesse = { 3, 7 }, Angle = 20, Tourne = 40, Debit = if LEGER then 9 else 20 }),
		O.emetteur(p, { Texture = "Etincelle", Vif = 2.4, Couleur = ColorSequence.new(VIF, FEU), Taille = { 0.8, 0.2 }, Transparence = { 0, 0.4 }, Vie = { 0.3, 0.7 }, Vitesse = { 12, 24 }, Angle = 55, Pesanteur = -50, Sens = Enum.ParticleOrientation.VelocityParallel, Debit = if LEGER then 14 else 36 }),
	}
	local x = O.volutes(Color3.fromRGB(50, 46, 48), 4)
	x.Debit = if LEGER then 3 else 7
	x.Vie = { 0.9, 1.6 }
	x.Vitesse = { 6, 11 }
	table.insert(jets, O.emetteur(p, x))
	local lampe = Instance.new("PointLight")
	lampe.Color, lampe.Range, lampe.Brightness = FEU, 16, 2.4
	lampe.Parent = p
	for _, e in jets do
		e.Enabled = true
	end
	local son = SonController.boucle("Lave", p)
	SonController.doser(son, 1)
	SonController.jouer("LaveMord", p)
	return { Support = p, Jets = jets, Son = son, Lampe = lampe }
end

function EffetsCarte.eteindre(b: Brulure)
	for _, e in b.Jets do
		e.Enabled = false
	end
	SonController.doser(b.Son, 0)
	b.Lampe:Destroy()
	task.delay(1.8, function()
		b.Support:Destroy()
	end)
end

-- Quelqu'un entre dans un passage, ou en ressort : la déchirure s'ouvre et se referme.
function EffetsCarte.passage(cadre: CFrame, couleur: Color3)
	local place = (cadre * CFrame.new(0, 4.4, -0.6)).Position
	local p = O.support(place, 1.4)
	O.eclair(p, 22, 0.25, couleur)
	O.eclat(p, 9, couleur, 0.16)
	O.anneau(place, cadre.LookVector, 16, 0.35, couleur, "Souffle")
	O.crepiter(place, 5, 0.35, couleur)
	SonController.jouer("Passage", p)
end

-- Un tube reçoit le courant, ou le perd.
function EffetsCarte.gresiller(position: Vector3)
	local p = O.support(position, 1.2)
	O.etincelles(p, if LEGER then 6 else 14, Color3.fromRGB(214, 232, 255), 80)
end

-- Le train vient de cogner un robot.
function EffetsCarte.train(position: Vector3)
	local p = O.support(position + HAUT * 3, 2)
	O.eclair(p, 34, 0.25)
	O.eclat(p, 13, VIF, 0.12)
	O.anneau(position + HAUT * 3, HAUT, 22, 0.35, ORANGE, "Souffle")
	O.etincelles(p, if LEGER then 26 else 70)
	O.eclats(position + HAUT * 3, HAUT, if LEGER then 3 else 8)
	O.secousse(position, 1.8)
	SonController.jouer("TrainCogne", p)
end

-- Une presse se verrouille : elle va tomber.
function EffetsCarte.armer(cadre: CFrame)
	SonController.jouer("PresseArme", O.support((cadre * CFrame.new(0, 16, 0)).Position, 2))
end

-- Elle s'abat : de la poussière chassée des deux côtés, des étincelles au ras du bélier.
function EffetsCarte.presse(cadre: CFrame, large: number, long: number)
	local ici = cadre.Position + HAUT * 1.4
	local p = O.support(ici, 2.5)
	p.CFrame = cadre + HAUT * 1.4
	p.Size = Vector3.new(large * 1.8, 0.2, long * 1.8)
	SonController.jouer("Presse", p)
	O.secousse(ici, 0.9)
	O.etincelles(p, if LEGER then 10 else 26, ORANGE, 85)
	for _, sens in { -1, 1 } do
		local bord = O.support((cadre * CFrame.new(0, 1.4, sens * long)).Position, 2)
		bord.CFrame = CFrame.lookAlong(bord.Position, cadre.LookVector * -sens)
		bord.Size = Vector3.new(large * 1.8, 0.4, 0.4)
		local souffle = O.volutes(Color3.fromRGB(150, 146, 142), 5)
		souffle.Vie, souffle.Vitesse, souffle.Angle = { 0.4, 0.8 }, { 12, 24 }, 12
		local e = O.emetteur(bord, souffle)
		e.EmissionDirection = Enum.NormalId.Front
		e:Emit(if LEGER then 4 else 9)
	end
end

-- La foudre va tomber là : le cercle exact au sol, un anneau qui se referme, quelques arcs. `delai` : secondes.
function EffetsCarte.viser(place: Vector3, rayon: number, delai: number)
	local p = O.support(place + HAUT * 0.16, delai + 0.1)
	p.Size = Vector3.new(rayon * 2, 0.05, rayon * 2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 14
	gui.LightInfluence, gui.Brightness = 0, 2
	local function image(texture: number, taille: number, voile: number): ImageLabel
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.Size = UDim2.fromScale(taille, taille)
		i.Image = `rbxassetid://{texture}`
		i.ImageColor3 = FOUDRE
		i.ImageTransparency = voile
		i.Parent = gui
		return i
	end
	local fixe = image(Assets.Effets.Cercle, 1, 1)
	fixe.Rotation = math.random(0, 359)
	image(Assets.Effets.Anneau, 1.04, 0.1)
	local ferme = image(Assets.Effets.Anneau, 1, 0.35)
	gui.Parent = p
	TweenService:Create(fixe, TweenInfo.new(0.25), { ImageTransparency = 0.45 }):Play()
	TweenService:Create(ferme, TweenInfo.new(delai, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(0.04, 0.04), ImageTransparency = 0 }):Play()
	local lampe = Instance.new("PointLight")
	lampe.Color, lampe.Range, lampe.Brightness = FOUDRE, rayon * 1.2, 0.6
	lampe.Parent = p
	TweenService:Create(lampe, TweenInfo.new(delai), { Brightness = 3 }):Play()
	if not LEGER then
		O.crepiter(place + HAUT * 1.2, 4, delai * 0.9, FOUDRE)
	end
end

-- Elle tombe. Le cercle disait où : tout ce qui est dedans la prend. Un éclair ramifié, sa trace qui court sur le sol, de la vapeur.
local VIOLET = Color3.fromRGB(116, 96, 255)
function EffetsCarte.foudre(place: Vector3, rayon: number)
	local p = O.support(place + HAUT * 1.2, 3)
	O.foudre(place + Vector3.new(math.random(-46, 46), 190, math.random(-46, 46)), place, FOUDRE, 7.5, 0.62, if LEGER then 1 else 4)
	O.eclair(p, 64, 0.3, FOUDRE)
	O.eclat(p, 17, FOUDRE, 0.13)
	-- Ses racines, à plat : elles s'éteignent des pointes vers le centre.
	local sol = O.support(place, 2)
	sol.CFrame = O.dresser(place + HAUT * 0.25, HAUT)
	local racines = O.emetteur(sol, { Texture = "Ramure", Couleur = ColorSequence.new(FOUDRE:Lerp(BLANC, 0.4), VIOLET), Taille = { rayon * 1.5, rayon * 2.05, rayon * 2.1 }, Transparence = { 0, 0.05, 0.35, 0.75, 1 }, Vie = { 0.95, 0.95 }, Vitesse = { 0.02, 0.02 }, Angle = 0, Sens = Enum.ParticleOrientation.VelocityPerpendicular, Tourne = 0 })
	racines.Brightness = 3
	racines:Emit(1)
	O.anneau(place, HAUT, rayon * 2, 0.4, FOUDRE, "Souffle", true)
	O.etincelles(p, if LEGER then 14 else 40, Color3.fromRGB(214, 226, 255), 75)
	O.crepiter(place + HAUT * 2, 9, 0.55, FOUDRE)
	O.brulure(place, HAUT, 9)
	O.secousse(place, 1.4)
	SonController.jouer("Foudre", p)
	task.delay(0.1, function()
		local vapeur = O.volutes(Color3.fromRGB(150, 160, 184), 7)
		vapeur.Vie, vapeur.Vitesse, vapeur.Angle = { 0.8, 1.6 }, { 5, 13 }, 60
		vapeur.Transparence = { 0.45, 0.6, 1 }
		O.emetteur(p, vapeur):Emit(if LEGER then 3 else 7)
	end)
end

-- Un éclair au loin, derrière la carte : on le voit, puis le tonnerre arrive (CielCarte).
function EffetsCarte.lointain(centre: Vector3, force: number)
	local camera = workspace.CurrentCamera
	local regard = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local cap = math.atan2(regard.X, regard.Z) + (math.random() - 0.5) * 1.8 -- plutôt devant nous
	local pied = centre + Vector3.new(math.sin(cap), 0, math.cos(cap)) * math.random(620, 900) - HAUT * 20
	O.foudre(pied + Vector3.new(math.random(-110, 110), 470, math.random(-110, 110)), pied, FOUDRE, 16 + 12 * force, 0.7, if LEGER then 2 else 5)
end

return EffetsCarte

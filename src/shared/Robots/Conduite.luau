--!strict
-- Fait avancer la racine d'un robot : même code pour un joueur (sur son écran) et pour l'IA (serveur).

local Reglages = require(script.Parent.Arachnide)
local Combat = require(script.Parent.Combat)
local Equilibre = require(script.Parent.Equilibre)

export type Conduite = { Vitesse: Vector3, Lacet: number, Rotation: number }

local Conduite = {}

local PRISE = 0.45 -- allure pendant qu'une pince tient une patte
local TOMBE = 0.2 -- allure maximum pendant une chute : il rampe
local BAISSE = 1.7 -- à terre, la racine descend d'autant
local COINS =
	{ Vector3.zero, Vector3.new(2.6, 0, 2.6), Vector3.new(-2.6, 0, 2.6), Vector3.new(2.6, 0, -2.6), Vector3.new(-2.6, 0, -2.6) }

function Conduite.nouvelle(racine: BasePart): Conduite
	local _, y = racine.CFrame:ToOrientation()
	return { Vitesse = Vector3.zero, Lacet = y, Rotation = 0 }
end

-- Hauteur moyenne du sol sous le robot ; nil s'il n'y a rien dessous.
local function hauteurSol(cf: CFrame, rayon: RaycastParams): number?
	local somme, n = 0, 0
	for _, d in COINS do
		local touche = workspace:Raycast(cf * d, Vector3.new(0, -9, 0), rayon)
		if touche then
			somme += touche.Position.Y
			n += 1
		end
	end
	return if n > 0 then somme / n else nil
end

-- Coup reçu : le robot est repoussé, puis freine tout seul.
function Conduite.pousser(c: Conduite, poussee: Vector3)
	c.Vitesse += poussee
end

-- `voulu` : direction dans le monde, longueur 0 à 1.
function Conduite.avancer(c: Conduite, r: BasePart, voulu: Vector3, dt: number, rayon: RaycastParams)
	local modele = r.Parent
	local moteur = r:FindFirstChild("Moteur") :: LinearVelocity?
	local cap = r:FindFirstChild("Cap") :: AlignOrientation?
	if not (modele and moteur and cap) or modele:GetAttribute("Detruit") then
		return
	end
	local etat = Equilibre.etat(modele:GetAttribute("Pattes") :: string?)
	local chute = modele:GetAttribute("Chute") == true

	local allure = etat.Allure * (if modele:GetAttribute("Prise") then PRISE else 1)
	if modele:GetAttribute("Bloque") then
		allure *= Combat.AllureGarde
	end
	if modele:GetAttribute("Repare") then
		allure = 0
	end
	if chute then
		allure = math.min(allure, TOMBE)
	end

	-- Un robot bancal est tiré du côté où il lui manque des pattes : il faut corriger sa route.
	local tire = CFrame.Angles(0, c.Lacet, 0):VectorToWorldSpace(etat.Penche) * 1.6 * voulu.Magnitude
	local but3 = (voulu + tire) * Reglages.Vitesse * allure
	if but3.Magnitude > Reglages.Vitesse * allure then
		but3 = but3.Unit * Reglages.Vitesse * allure
	end
	local ecart = but3 - c.Vitesse
	local pas = Reglages.Acceleration * dt
	c.Vitesse = if ecart.Magnitude > pas then c.Vitesse + ecart.Unit * pas else but3

	-- Le robot marche tout de suite dans la bonne direction et se tourne en chemin.
	local but = 0
	if voulu.Magnitude > 0.05 then
		local reste = (math.atan2(-voulu.X, -voulu.Z) - c.Lacet + math.pi) % (2 * math.pi) - math.pi
		local maximum = Reglages.Rotation * etat.Tourne
		but = math.clamp(reste * 5, -maximum, maximum)
	end
	c.Rotation += (but - c.Rotation) * (1 - math.exp(-10 * dt))
	c.Lacet += c.Rotation * dt
	cap.CFrame = CFrame.Angles(0, c.Lacet, 0)

	local force = r:GetMass() * 700
	local sol = hauteurSol(r.CFrame, rayon)
	if sol then
		local hauteur = Reglages.Racine.Hauteur - (if chute or not etat.Debout then BAISSE else 0)
		local montee = math.clamp((sol + hauteur - r.Position.Y) * 10, -30, 14)
		moteur.MaxAxesForce = Vector3.new(force, force, force)
		moteur.VectorVelocity = c.Vitesse + Vector3.new(0, montee, 0)
	else
		moteur.MaxAxesForce = Vector3.new(force, 0, force)
		moteur.VectorVelocity = c.Vitesse
	end
end

return Conduite

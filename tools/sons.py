"""Fabrique les sons du combat par calcul (aucun son emprunté) : assets/sons/<Nom>.ogg.
  python3 tools/sons.py, puis python3 tools/envoyer_modele.py --sons"""
import os, subprocess
import numpy as np

F = 44100
DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sons")
rng = np.random.default_rng(7)


def temps(d):
    return np.arange(int(F * d)) / F


def filtre(x, bas, haut):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / F)
    s *= 1 / (1 + (bas / np.maximum(f, 1)) ** 4) / (1 + (f / haut) ** 4)
    return np.fft.irfft(s, len(x))


def souffle(t, bas, haut, chute, attaque=0.002):
    x = filtre(rng.normal(size=len(t)), bas, haut)
    return x / np.abs(x).max() * np.exp(-t / chute) * np.minimum(t / attaque, 1)


def glisse(t, f0, f1, vitesse, chute):
    f = f1 + (f0 - f1) * np.exp(-t / vitesse)
    return np.sin(2 * np.pi * np.cumsum(f) / F) * np.exp(-t / chute)


def metal(t, base, chute):
    return sum(np.sin(2 * np.pi * base * r * t + i) * np.exp(-t / (chute / (1 + i * 0.5))) / (1 + i * 0.6)
               for i, r in enumerate((1, 1.48, 2.09, 2.76, 3.91, 5.43)))


def enregistrer(nom, x):
    x = np.tanh(x * 1.6)
    x = x / np.abs(x).max() * 0.85
    n = int(F * 0.02)
    x[-n:] *= np.linspace(1, 0, n)
    os.makedirs(DOSSIER, exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(F), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", os.path.join(DOSSIER, nom + ".ogg")],
                   input=x.astype(np.float32).tobytes(), check=True)


t = temps(0.9)
enregistrer("Tir", glisse(t, 190, 42, 0.05, 0.22) + 0.7 * souffle(t, 200, 5000, 0.07) + 0.25 * glisse(t, 1500, 200, 0.05, 0.09))
t = temps(0.6)
enregistrer("Impact", 0.6 * metal(t, 310, 0.16) + 0.8 * souffle(t, 300, 7000, 0.04) + 0.6 * glisse(t, 160, 60, 0.03, 0.08))
t = temps(1.3)  # tôle déchirée : rafale de petits craquements, puis chute métallique
craque = souffle(t, 700, 9000, 0.3) * (rng.random(len(t) // 400 + 1).repeat(400)[: len(t)] ** 2)
enregistrer("Arrache", 1.3 * craque + 0.5 * metal(t, 170, 0.4) + 0.6 * glisse(t, 120, 45, 0.08, 0.2))
t = temps(2.2)
enregistrer("Explosion", glisse(t, 110, 28, 0.15, 0.55) + 0.9 * souffle(t, 30, 900, 0.5) + 0.5 * souffle(t, 400, 6000, 0.12) + 0.12 * metal(t, 130, 0.7))

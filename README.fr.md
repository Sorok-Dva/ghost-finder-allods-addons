# Ghost Finder FR

[English](README.md) | Français

Addon Allods Online pour le client français. Il scanne en continu les unités visibles et signale les candidats fantômes niveau 99 neutres qui ne sont pas déjà dans la liste des fantômes connus.

## Installation

Clone ou copie ce dépôt sous le nom `GhostFinderFR` dans :

```text
data/Mods/Addons/
```

L'addon démarre automatiquement via `AddonDesc.(UIAddon).xdb`.

## Fonctionnement

- Scan continu via les événements d'unités, détecteurs, zone, carte et timer d'une seconde.
- Filtre les candidats par niveau 99, relation non hostile, non joueur, non familier, vivant, et nom français inconnu.
- Affiche le meilleur candidat à l'écran et écrit une ligne dans le chat.
- Surligne la cible et attache un gros marqueur rouge 3D au-dessus d'elle, avec un marqueur 2D de secours.

La liste des noms français connus se trouve dans `Scripts/Main.lua`, table `knownGhostNames`.

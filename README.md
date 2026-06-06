# Ghost Finder FR

English | [Français](README.fr.md)

Allods Online addon for the French client that continuously scans visible units and highlights likely level 99 neutral ghost candidates that are not already in the known ghost list.

## Installation

Clone or copy this repository as `GhostFinderFR` inside:

```text
data/Mods/Addons/
```

The addon auto-starts from `AddonDesc.(UIAddon).xdb`.

## Behavior

- Scans continuously through unit, detector, zone, map, and one-second refresh events.
- Filters candidates by level 99, non-hostile relation, non-player, non-pet, alive state, and unknown French name.
- Displays the best candidate name on screen and logs it in chat.
- Highlights the candidate and attaches a large red 3D marker above the target, with a 2D marker fallback.

The known French names are stored in `Scripts/Main.lua` in `knownGhostNames`.

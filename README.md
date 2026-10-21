# Graphwar — TI-Nspire CX II-T

Artillery duel game where you shoot by typing mathematical functions. Remake of the classic Graphwar for the TI-Nspire CX II-T calculator.

## Gameplay

Two players (or one vs AI) take turns entering mathematical functions. The function's graph is the projectile's trajectory. Hit the enemy soldiers while avoiding obstacles and your own teammates.

### Features
- **Pass & Play** or **vs AI** (Easy/Medium/Hard)
- 1–3 soldiers per player
- Destructible obstacles with visible holes
- Friendly fire enabled
- Adjustable time limit (30s / 60s / Unlimited)
- Function history with up/down arrow navigation
- Live trajectory preview

## Platform

| Spec | Value |
|------|-------|
| Target | TI-Nspire CX II-T (non-CAS) |
| Language | Lua 5.1.4 |
| Screen | 320×240 px, 16-bit color |
| API Level | 2.0+ |

## How to Install

1. Open the TI-Nspire CAS Student Software or TI-Nspire Computer Link
2. Create a new `.tns` document
3. Insert a Script Editor page
4. Copy the contents of `graphwar.lua` into the script
5. Set the script to run on document open
6. Transfer to your calculator

## File Structure

```
graphwar.lua    — Complete game (single file, ~2400 lines)
README.md       — This file
DESIGN.md       — Design documentation and game flow
```

## Controls

| Key | Action |
|-----|--------|
| Character keys | Type function (e.g., `sin(x)`, `x^2`, `-0.5x+2`) |
| Enter | Fire |
| Up/Down arrows | Navigate function history |
| Clear / Backspace | Delete last character |
| Tab | Insert function template |
| Menu | Return to main menu |

## License

MIT — see [LICENSE](./LICENSE).
# Graphwar TI-Nspire - Design Document

## 1. Game Flow - Step by Step

### 1.1 Application Launch
```
Document opens → on.construction() → Initialize game state → Show Main Menu
```

### 1.2 Main Menu Screen
```
┌─────────────────────────────────────┐
│         GRAPHWAR                    │
│  ┌─────────────────────────────┐    │
│  │  ▶ New Game                 │    │
│  │   Load Game                 │    │
│  │   Settings                  │    │
│  │   Help                      │    │
│  │   About                     │    │
│  └─────────────────────────────┘    │
│                                     │
│  [Touchpad] Navigate  [·] Select   │
│  [d] Quit                          │
└─────────────────────────────────────┘
```

### 1.3 New Game Setup Flow
```
New Game → Player Setup → Game Settings → Map Generation → Game Start
```

**Player Setup Screen:**
```
┌─────────────────────────────────────┐
│         PLAYER SETUP                │
│  ┌─────────────────────────────┐    │
│  │  Player 1: [Human]          │    │
│  │  Team: [Red] ◀ ▶            │    │
│  │  Soldiers: [3] ◀ ▶          │    │
│  │  ─────────────────────      │    │
│  │  Player 2: [AI - Easy]      │    │
│  │  Team: [Blue] ◀ ▶           │    │
│  │  Soldiers: [3] ◀ ▶          │    │
│  │  ─────────────────────      │    │
│  │  [Add Player]  [Remove]     │    │
│  │  ─────────────────────      │    │
│  │  ▶ Start Game               │    │
│  │     Back                    │    │
│  └─────────────────────────────┘    │
│  [Touchpad] Navigate  [·] Select   │
│  [b] Context Menu  [d] Back        │
└─────────────────────────────────────┘
```

**Game Settings Screen:**
```
┌─────────────────────────────────────┐
│         GAME SETTINGS               │
│  ┌─────────────────────────────┐    │
│  │  Mode: [Normal] ◀ ▶         │    │
│  │     Normal / 1st ODE / 2nd ODE│    │
│  │  ─────────────────────      │    │
│  │  Turn Time: [60s] ◀ ▶       │    │
│  │  Map: [Random] ◀ ▶          │    │
│  │     Random / Preset 1 / 2/3 │    │
│  │  ─────────────────────      │    │
│  │  Friendly Fire: [On] ◀ ▶    │    │
│  │  Show Trajectory: [On] ◀ ▶  │    │
│  │  ─────────────────────      │    │
│  │  ▶ Start Game               │    │
│  │     Back                    │    │
│  └─────────────────────────────┘    │
└─────────────────────────────────────┘
```

### 1.4 In-Game Flow (Per Turn)
```
┌─────────────────────────────────────────────────────────┐
│ TURN START                                              │
│ 1. Highlight current player's active soldier            │
│ 2. Show "Your Turn" indicator                           │
│ 3. Start 60-second timer                                │
│ 4. Enable function input mode                           │
└─────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────┐
│ FUNCTION INPUT PHASE                                    │
│                                                         │
│ Screen shows:                                           │
│ ┌─────────────────────────────────────────────────────┐│
│ │  y = sin(x/5)*10                                    ││
│ │  ─────────────────────                              ││
│ │  [Graph Preview updates in real-time]              ││
│ └─────────────────────────────────────────────────────┘│
│                                                         │
│ Controls:                                               │
│ • Touchpad/Arrows: Move cursor in input line           │
│ • Number keys: Type digits                             │
│ • [g] + key: Type letters (sin, cos, etc.)            │
│ • [t]: Math template palette (√, ^, frac, etc.)        │
│ • [/q]: √  [/s]: log  [/u]: ln  [/p]: fraction        │
│ • [·] or [Enter]: Confirm & Fire                       │
│ • [d]: Cancel / Clear input                            │
│ • [b]: Open context menu (functions, templates)        │
└─────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────┐
│ TRAJECTORY ANIMATION PHASE                              │
│                                                         │
│ • Function draws from soldier outward                   │
│ • Animation speed: ~10 steps/frame                      │
│ • Real-time collision detection                         │
│ • Timer pauses during animation                         │
│                                                         │
│ On Hit:                                                 │
│   → Explosion animation at impact point                 │
│   → Soldier death animation                             │
│   → Check win condition                                 │
│ On Miss/Explode:                                        │
│   → Function fades out                                  │
│   → "Miss" or "Invalid function" message               │
└─────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────┐
│ TURN END                                                │
│ • Update scores                                         │
│ • Check victory (team eliminated?)                      │
│ • Next player's turn                                    │
│ • Repeat                                                │
└─────────────────────────────────────────────────────────┘
```

### 1.5 Special Mode: 2nd Order ODE (Angle Control)
```
During function input for 2nd ODE mode:
┌─────────────────────────────────────────────────────────┐
│  y'' = -y + 0.1*y' + sin(x)                            │
│  Angle: 45° ◀ ▶                                        │
│  ─────────────────────                                 │
│  [Up/Down Arrows]: Adjust firing angle                 │
│  [Left/Right]: Fine adjust (1°)                        │
│  [g] + [Up/Down]: Coarse adjust (15°)                  │
│  [·]: Fire with current angle                          │
└─────────────────────────────────────────────────────────┘
```

### 1.6 Pause Menu (accessible during game)
```
Press [b] or [d] during game:
┌─────────────────────────────────────┐
│         PAUSED                      │
│  ┌─────────────────────────────┐    │
│  │  ▶ Resume                   │    │
│  │   Restart Turn              │    │
│  │   Settings                  │    │
│  │   Show Functions            │    │
│  │   ─────────────────────     │    │
│  │   Save & Quit               │    │
│  │   Quit to Menu              │    │
│  └─────────────────────────────┘    │
└─────────────────────────────────────┘
```

### 1.7 Game Over Screen
```
┌─────────────────────────────────────┐
│         GAME OVER                   │
│                                     │
│     🏆  RED TEAM WINS!  🏆          │
│                                     │
│  Final Score:                       │
│  Red:  3 soldiers remaining         │
│  Blue: 0 soldiers remaining         │
│                                     │
│  ┌─────────────────────────────┐    │
│  │  ▶ Play Again               │    │
│  │   Main Menu                 │    │
│  │   Save Replay               │    │
│  └─────────────────────────────┘    │
└─────────────────────────────────────┘
```

---

## 2. Complete Button Mapping

### 2.1 Physical Keys (TI-Nspire CX II-T)

| Key | Symbol | In-Game Function | Menu/Input Function |
|-----|--------|------------------|---------------------|
| **Touchpad Center** | (click) | Select/Confirm | Click button, select menu item |
| **Touchpad Swipe** | (gesture) | Move cursor/aim | Navigate menus, move text cursor |
| **Touchpad Edges** | ◀ ▶ ▲ ▼ | Navigate/Adjust | Arrow keys (menu nav, angle adjust) |
| **Enter** | · | Fire function / Select | Confirm selection, evaluate |
| **Escape** | d | Cancel / Pause / Quit | Back, clear input, pause menu |
| **Menu** | b | Context menu | Open game menu, app menu |
| **Document** | ~ | Document menu | (System - may not be catchable) |
| **Tab** | e | Next field | Cycle through UI elements |
| **Shift** | g | Uppercase / Modifier | Letters, secondary functions |
| **Ctrl** | / | Shortcuts | Math templates, symbols |
| **Del** | . | Delete char | Backspace in input |
| **Clear** | (backspace) | Clear all | Clear input line |
| **Vars** | h | Variables | (Future: saved functions) |
| **Scratchpad** | » | (System) | Not available to Lua |

### 2.2 Ctrl (/) Shortcuts - Math Input

| Shortcut | Character | Use Case |
|----------|-----------|----------|
| `/q` | √ | Square root template |
| `/s` | log | Log base 10 |
| `/u` | ln | Natural log |
| `/p` | □/□ | Fraction template |
| `/^` | ^ | Power |
| `/(` | [ | Left bracket |
| `/)` | ] | Right bracket |
| `/k` | Symbol palette | Open symbol picker |
| `t` | Math template | Template palette |
| `µ` | Trig palette | sin, cos, tan, etc. |
| `¹` | π palette | π, e, ∞ |
| `/=` | = ≠ ≤ ≥ | Relation palette |
| `º` | Marks palette | ?, !, %, etc. |

### 2.3 Letter Input (via g + key)
```
g + s = s    g + i = i    g + n = n    → "sin"
g + c = c    g + o = o    g + s = s    → "cos"
g + t = t    g + a = a    g + n = n    → "tan"
g + a = a    g + b = b    g + s = s    → "abs"
g + l = l    g + o = o    g + g = g    → "log"
g + e = e    g + x = x    g + p = p    → "exp"
```

### 2.4 Context-Dependent Controls

| Context | Touchpad Swipe | Arrows | Enter (·) | Escape (d) | Menu (b) |
|---------|----------------|--------|-----------|------------|----------|
| **Main Menu** | Navigate | Navigate | Select | Quit | - |
| **Player Setup** | Navigate | Navigate | Toggle/Select | Back | Context menu |
| **Function Input** | Move cursor | Move cursor | Fire | Clear/Cancel | Templates menu |
| **2nd ODE Angle** | - | Adjust angle | Fire | Cancel angle | - |
| **Trajectory** | - | - | Skip anim | Pause | Pause |
| **Pause Menu** | Navigate | Navigate | Select | Resume | - |
| **Game Over** | Navigate | Navigate | Select | - | - |

---

## 3. UI/UX Inspired by TI-Nspire Graphing App

### 3.1 Graph Screen Layout (TI-Nspire Style)
```
┌─────────────────────────────────────────────┐
│  GRAPHWAR                    Turn: RED  45s │  ← Status bar (top)
├─────────────────────────────────────────────┤
│                                             │
│           GRAPH AREA (320×200)              │  ← Main graph
│  ◀  Y-axis (15 to -15)                     │
│  │   ● Red Soldier                         │
│  │    \                                    │
│  │     \  Trajectory (animated)            │
│  │      \                                  │
│  │       ● Blue Soldier                   │
│  │                                        │
│  └────────────────────────────────────────┘  │
│  X-axis (-25 to 25)              0    25    │
├─────────────────────────────────────────────┤
│  y = sin(x/5)*10          [Graph Preview]  │  ← Input line (bottom)
│  ┌─────────────────────────────────────┐   │
│  │ sin( █ )/5*10                       │   │  ← Cursor position
│  └─────────────────────────────────────┘   │
└─────────────────────────────────────────────┘
```

### 3.2 Key UI Behaviors from Native Graph App

1. **Entry Line Behavior**
   - Appears at bottom when editing
   - Disappears after Enter to show full graph
   - `Tab` or `Ctrl+G` toggles entry line visibility
   - Multiple function slots (f1, f2, f3...) → We use single slot per turn

2. **Trace Mode**
   - `b > Trace > Graph Trace` (b 5 1)
   - Shows coordinates at cursor
   - We adapt: Show trajectory preview coordinates

3. **Zoom/Window**
   - `b > Window/Zoom` (b 4)
   - We: Fixed window [-25,25]×[-15,15] for gameplay
   - Pinch/pan via touchpad for spectator mode

4. **Graph Manipulation**
   - Grab vertex → translate
   - Grab curve → dilate
   - We: Not applicable (function is projectile)

5. **Equation Templates**
   - `b > Graph Entry/Edit` → templates
   - We: `/` key shortcuts + `b` context menu

### 3.3 Visual Style Guidelines

| Element | TI-Nspire Style | Our Adaptation |
|---------|-----------------|----------------|
| Axes | Black, 1px, centered | Same, labeled -25..25, -15..15 |
| Grid | Light gray, 1 unit major, 0.5 minor | Subtle, 5-unit major |
| Functions | Colored lines, 2px | Player color, 2px animated |
| Points | Hollow circles, labeled | Soldier sprites, team colors |
| Selection | Thick highlight, coords | Current soldier pulse |
| Entry line | Bottom, semi-transparent bg | Bottom, dark bg, monospace font |
| Menus | White bg, blue highlight | Dark theme, accent color |

### 3.4 Color Scheme (16-bit Color)
```lua
COLORS = {
    -- Background
    BG_DARK = 0x1A1A2E,      -- Dark navy
    BG_GRAPH = 0x0F0F1A,     -- Graph area bg
    BG_INPUT = 0x16213E,     -- Input line bg
    
    -- Axes & Grid
    AXIS = 0xFFFFFF,         -- White axes
    GRID_MAJOR = 0x333355,   -- Major grid
    GRID_MINOR = 0x222244,   -- Minor grid
    LABEL = 0xCCCCCC,        -- Axis labels
    
    -- Teams
    RED_TEAM = 0xE94560,     -- Red team
    BLUE_TEAM = 0x0F3460,    -- Blue team
    GREEN_TEAM = 0x4ECCA3,   -- Green team
    YELLOW_TEAM = 0xFFD60A,  -- Yellow team
    
    -- UI
    TEXT_PRIMARY = 0xFFFFFF,
    TEXT_SECONDARY = 0xAAAAAA,
    ACCENT = 0xE94560,
    SELECTION = 0xFFD60A,
    WARNING = 0xFF6B35,
    
    -- Trajectory
    TRAJECTORY_ALPHA = 0.8,
    EXPLOSION = 0xFF6B35,
}
```

---

## 4. Game Mechanics Deep Dive

### 4.1 Coordinate System
```
Game World:          Screen (320×240):
┌─────────────┐      ┌──────────────────┐
│  y: 15      │      │  (0,0)  (320,0)  │
│   ▲         │      │    ┌──────────┐   │
│   │         │      │    │  GRAPH   │   │
│   │  x: -25 │      │    │  320×200 │   │
│   │   ●────►│      │    │          │   │
│   │         │      │    │ y=0 at   │   │
│   └─────────┘      │    │ center   │   │
      25             │    └──────────┘   │
                     │  (0,240) (320,240)│
                     └──────────────────┘
```

**Transform Functions:**
```lua
-- Game → Screen
function gameToScreen(gx, gy)
    local sx = 160 + gx * 6.4      -- 320/50 = 6.4 px per game unit
    local sy = 120 - gy * 8        -- 240/30 = 8 px per game unit (Y flipped)
    return math.floor(sx), math.floor(sy)
end

-- Screen → Game
function screenToGame(sx, sy)
    local gx = (sx - 160) / 6.4
    local gy = (120 - sy) / 8
    return gx, gy
end
```

### 4.2 Soldier Positioning
- **Team 1 (Red):** x ∈ [-25, -5], random y ∈ [-10, 10]
- **Team 2 (Blue):** x ∈ [5, 25], random y ∈ [-10, 10]
- **Min separation:** 3 units between soldiers
- **Soldier radius:** 10 game units (≈64px screen)

### 4.3 Obstacle Generation
```lua
-- Circular obstacles (like Graphwar)
-- 3-8 circles, radius 2-8 units
-- Avoid spawn zones near soldiers
obstacles = {
    {x = -10, y = 5, r = 4},
    {x = 0, y = -8, r = 6},
    {x = 15, y = 3, r = 3},
    -- etc.
}
```

### 4.4 Function Evaluation & Trajectory

**Normal Mode: y = f(x) + c**
```lua
-- c calculated so f(soldier_x) + c = soldier_y
c = soldier_y - f(soldier_x)
-- Trajectory: points from soldier_x to +25 (or -25 for team 2)
```

**1st Order ODE: y' = f(x, y)**
```lua
-- RK4 integration from soldier position
-- Step until: x > 25, hit obstacle, hit soldier, or y = NaN/Inf
```

**2nd Order ODE: y'' = f(x, y, y')**
```lua
-- RK4 for system: dy/dx = y', dy'/dx = f(x, y, y')
-- Initial: y = soldier_y, y' = tan(angle)
-- Angle controlled by player
```

### 4.5 Collision Detection
```lua
function checkCollisions(trajectory, obstacles, soldiers)
    for i = 2, #trajectory do
        local x1, y1 = trajectory[i-1], trajectory[i]
        local x2, y2 = trajectory[i], trajectory[i]
        
        -- Check obstacle collision (circle)
        for _, obs in ipairs(obstacles) do
            if lineCircleIntersect(x1, y1, x2, y2, obs.x, obs.y, obs.r) then
                return "obstacle", obs, i
            end
        end
        
        -- Check soldier collision
        for _, soldier in ipairs(soldiers) do
            if soldier.alive and pointInCircle(x2, y2, soldier.x, soldier.y, SOLDIER_RADIUS) then
                return "soldier", soldier, i
            end
        end
        
        -- Check bounds
        if x2 > 25 or x2 < -25 or y2 > 15 or y2 < -15 then
            return "bounds", nil, i
        end
        
        -- Check NaN/Inf (function explosion)
        if y2 ~= y2 or y2 == math.huge or y2 == -math.huge then
            return "explosion", nil, i
        end
    end
    return "complete", nil, #trajectory
end
```

### 4.6 Turn System
```lua
TURN_PHASES = {
    "INPUT",      -- Player types function
    "ANIMATING",  -- Trajectory drawing
    "RESOLVING",  -- Explosion, deaths
    "TRANSITION"  -- Next player
}

TURN_TIME = 60000  -- 60 seconds in ms
```

### 4.7 Victory Conditions
- **Team Elimination:** All soldiers of one team dead
- **Last Man Standing:** Only one soldier alive
- **Timeout:** (Optional) Turn timer expires → skip turn

---

## 5. Technical Architecture (Computer Prototype)

### 5.1 LÖVE Project Structure
```
graphwar-love/
├── main.lua
├── conf.lua
├── src/
│   ├── core/
│   │   ├── state.lua          -- State machine
│   │   ├── events.lua         -- Event bus
│   │   └── utils.lua          -- Math helpers
│   ├── parser/
│   │   ├── tokenizer.lua      -- Regex tokenizer
│   │   ├── shunting_yard.lua  -- Infix → RPN
│   │   ├── rpn_evaluator.lua  -- RPN evaluation
│   │   └── functions.lua      -- sin, cos, sqrt, etc.
│   ├── game/
│   │   ├── player.lua         -- Player & soldier
│   │   ├── turn.lua           -- Turn management
│   │   ├── trajectory.lua     -- Normal, ODE1, ODE2
│   │   ├── collision.lua      -- Hit detection
│   │   └── obstacle.lua       -- Map generation
│   ├── render/
│   │   ├── graph.lua          -- Axes, grid, coords
│   │   ├── trajectory.lua     -- Animated drawing
│   │   ├── soldiers.lua       -- Sprites/circles
│   │   ├── ui.lua             -- Input line, HUD, menus
│   │   └── effects.lua        -- Explosions, particles
│   └── screens/
│       ├── menu.lua
│       ├── setup.lua
│       ├── game.lua
│       ├── pause.lua
│       └── gameover.lua
├── assets/
│   ├── fonts/
│   └── shaders/
└── libs/
    └── (optional: bump, timer, etc.)
```

### 5.2 Key Classes (Lua OOP via metatables)

```lua
-- Parser Module
FunctionParser = {}
FunctionParser.tokenize(str) → tokens
FunctionParser.toRPN(tokens) → rpn_tokens
FunctionParser.evaluate(rpn, x, y, yprime) → number

-- Trajectory Module
Trajectory = {}
Trajectory.computeNormal(fn, soldier_x, soldier_y) → {x=..., y=...}
Trajectory.computeODE1(fn, x0, y0) → points
Trajectory.computeODE2(fn, x0, y0, angle) → points

-- Game State
GameState = {
    players = {},
    current_player = 1,
    current_soldier = 1,
    game_mode = "normal",
    obstacles = {},
    turn_timer = 60000,
    phase = "INPUT",
    trajectory = {},
    trajectory_index = 0,
    input_buffer = "",
    cursor_pos = 0,
}
```

---

## 6. TI-Nspire Port Considerations

### 6.1 File Structure for .tns
```
Graphwar.tns (created via TI-Nspire Software)
├── Script App: "Graphwar"
│   └── main.lua (all code inline or require'd)
├── Problem 1
│   └── Page 1.1 (Script App)
└── Resources (embedded in script via image.new)
```

### 6.2 Deployment Workflow
1. Write Lua code in external editor
2. Open TI-Nspire Student Software
3. Insert → Script Editor → Insert Script
4. Paste code, Set Script
5. Save as `Graphwar.tns`
6. Transfer to handheld via USB or test in emulator (Firebird)

### 6.3 Performance Budget (396 MHz ARM)
| Operation | Budget | Optimization |
|-----------|--------|--------------|
| Frame render | <16ms (60fps) | Minimize gc calls, batch drawPolyLine |
| RK4 step | <1ms | Reduce steps, cache evaluations |
| Parser | <5ms | Pre-compile to RPN |
| Input handling | <1ms | Simple buffer |
| State update | <2ms | Efficient tables |

### 6.4 Memory Management
- **Trajectory points:** Max 800 (vs 2000 PC)
- **Step size:** 0.15 (vs 0.05)
- **Images:** None (procedural graphics only)
- **Tables:** Reuse, avoid allocation in loops

---

## 7. Implementation Priority (MVP → Full)

### Phase 1: Core Engine (Week 1)
- [ ] Function parser (tokenizer + shunting-yard + evaluator)
- [ ] Normal mode trajectory
- [ ] Basic rendering (axes, grid, trajectory line)
- [ ] Single player, single soldier, no obstacles

### Phase 2: Game Loop (Week 1-2)
- [ ] Turn system with timer
- [ ] Two players (Human vs AI placeholder)
- [ ] Collision detection
- [ ] Soldier death / win detection

### Phase 3: ODE Modes (Week 2)
- [ ] RK4 for 1st order ODE
- [ ] RK4 for 2nd order ODE + angle control
- [ ] Mode switching in settings

### Phase 4: Polish (Week 2-3)
- [ ] Obstacle generation
- [ ] Multiple soldiers per player
- [ ] AI opponent (pre-computed functions)
- [ ] Menu system (Toolpalette + custom)
- [ ] Save/Load via on.save/on.restore

### Phase 5: Calculator Port (Week 3)
- [ ] Port to TI-Nspire Lua
- [ ] Optimize for 320×240
- [ ] Implement input system (on.charIn + templates)
- [ ] Test on Firebird emulator
- [ ] Test on hardware

---

## 8. Testing Checklist

### Parser Tests
- [ ] `y = x^2` → parabola
- [ ] `y = sin(x)` → sine wave
- [ ] `y = 1/x` → hyperbola (handles asymptote)
- [ ] `y = sqrt(abs(x))` → sqrt with abs
- [ ] `y = 2*x + 3` ≡ `y = 2*x` (constant ignored)
- [ ] Implicit mult: `2x` → `2*x`, `x sin(x)` → `x*sin(x)`
- [ ] Parentheses: `(x+1)^2`

### Trajectory Tests
- [ ] Normal: starts at soldier, correct offset
- [ ] ODE1: follows slope field
- [ ] ODE2: angle changes trajectory
- [ ] Explosion on NaN/Inf
- [ ] Obstacle collision stops trajectory
- [ ] Soldier hit detection

### UI Tests
- [ ] Input buffer handles all chars
- [ ] Cursor movement works
- [ ] Templates insert correctly
- [ ] Angle adjust in 2nd ODE
- [ ] Timer counts down
- [ ] Pause/resume works

---

*Design Document v1.0 - 2026-08-29*
*Ready for prototype implementation*
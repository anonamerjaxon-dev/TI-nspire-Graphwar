-- ============================================================
--  GRAPHWAR  —  TI-Nspire CX II-T  (320 × 240  Lua 5.1)
--  Artillery game: write f(x), fire a trajectory.
--  Pass & Play / vs AI  —  up to 3 soldiers per player
--  Obstacles, friendly fire, adjustable time limit
-- ============================================================

-- ============================================================
--  1.  SCREEN  &  GAME  CONSTANTS
--      The TI-Nspire OS toolbar at the top is drawn by the OS
--      itself; we draw over the full 320×240 canvas.
-- ============================================================

local SW, SH = 320, 240

local BOT_OFF  = 27
local INPUT_H  = 28
local GRAPH_TOP = 0
local GRAPH_BOT = SH - BOT_OFF - INPUT_H   -- 185
local GRAPH_H  = GRAPH_BOT - GRAPH_TOP     -- 185

local SCALE    = 16
local ORIGIN_X = 160
local ORIGIN_Y = GRAPH_TOP + GRAPH_H / 2   -- 92.5

local WORLD_X_MIN, WORLD_X_MAX = -10, 10
local WORLD_Y_MIN, WORLD_Y_MAX = -5.5, 5.5

local SOLDIER_RADIUS = 0.35
local HIT_RADIUS     = 0.45
local OBSTACLE_HIT_RADIUS = 0.45

local MAX_TRAJ_STEPS = 600
local STEP_SIZE      = 0.04

local ANIM_STEPS_PER_FRAME = 25
local TIMER_PERIOD   = 0.07      -- ~14 fps

local PREVIEW_DEBOUNCE = 0.25

-- ============================================================
--  2.  COLOUR  PALETTE
-- ============================================================

local C = {
    BG       = 0xFFFFFF,
    GRID_BG  = 0xFFFFFF,
    BLACK    = 0x000000,
    GRID_MIN = 0xF0F0F0,
    GRID_MAJ = 0xDDDDDD,
    AXIS     = 0x999999,
    LABEL    = 0x555555,
    PREVIEW  = 0x888888,
    TRAJ     = 0x000000,
    SOLDIER  = 0x000000,
    DEAD     = 0xCCCCCC,
    RING     = 0x666666,
    TEXT     = 0x000000,
    MSG      = 0xCC0000,
    FLASH_COL = 0x000000,
    EXPLODE  = 0x444444,
    PARTICLE = 0xCC0000,
    MENU_BG  = 0xF2F2F2,
    MENU_SEL = 0xDDDDDD,
    MENU_BORDER = 0xBBBBBB,
    MENU_TEXT = 0x000000,
    PLACEHOLDER = 0xAAAAAA,
    ERROR_TEXT = 0x888888,
    CURSOR     = 0x000000,

    -- Team colours
    P1_FILL  = 0xCC3333,
    P1_RING  = 0xEE6666,
    P2_FILL  = 0x3366CC,
    P2_RING  = 0x6699EE,

    -- Obstacle
    OBS_FILL = 0xCCCCCC,
    OBS_BORDER = 0x999999,

    -- AI thinking
    AI_THINK = 0x888888,
}

-- ============================================================
--  3.  UI  TOOLKIT  MODULE
--      Reusable drawing helpers for menus, buttons, text, etc.
--      All manual UI can be built with these primitives.
-- ============================================================

local function setColor(gc, hex)
    gc:setColorRGB(
        math.floor(hex / 65536) % 256,
        math.floor(hex / 256)  % 256,
        hex % 256
    )
end

local UI = {}

-- Font presets (consistent across all UI)
UI.F = {
    TITLE    = {"sansserif", "b", 20},
    SUBTITLE = {"sansserif", "b", 12},
    BODY     = {"sansserif", "r", 11},
    BODY_B   = {"sansserif", "b", 11},
    SMALL    = {"sansserif", "r", 8},
    SMALL_B  = {"sansserif", "b", 8},
    TINY     = {"sansserif", "r", 7},
    TINY_B   = {"sansserif", "b", 7},
}

-- Apply a font preset
function UI.setFont(gc, preset)
    gc:setFont(preset[1], preset[2], preset[3])
end

-- Draw text centered horizontally within a region
-- x, w define the region; y is the top of the text
function UI.drawCentered(gc, text, x, y, w, position)
    position = position or "top"
    local tw = gc:getStringWidth(text)
    gc:drawString(text, x + (w - tw) / 2, y, position)
end

-- Draw a screen title (centered, bold, at top of screen)
function UI.drawTitle(gc, text, y, preset)
    local f = preset or UI.F.TITLE
    setColor(gc, C.BLACK)
    UI.setFont(gc, f)
    UI.drawCentered(gc, text, 0, y, SW, "top")
end

-- Draw a bottom hint bar (small, gray, centered)
function UI.drawHint(gc, text)
    setColor(gc, C.LABEL)
    UI.setFont(gc, UI.F.SMALL)
    UI.drawCentered(gc, text, 0, SH - 16, SW, "top")
end

-- Draw a background panel (filled rect + border)
function UI.drawPanel(gc, x, y, w, h, fillColor, borderColor)
    setColor(gc, fillColor or C.BG)
    gc:fillRect(x, y, w, h)
    if borderColor then
        setColor(gc, borderColor)
        gc:drawRect(x, y, w, h)
    end
end

-- Draw a button: label, optional selection highlight, optional description
-- opts: { selColor, borderColor, textColor, descColor, font, descFont }
function UI.drawButton(gc, x, y, w, h, label, selected, opts)
    opts = opts or {}
    local font = opts.font or UI.F.BODY
    local borderColor = opts.borderColor or C.MENU_BORDER
    local textColor = opts.textColor or C.MENU_TEXT

    if selected then
        setColor(gc, opts.selColor or C.MENU_SEL)
        gc:fillRect(x, y, w, h)
        font = opts.selFont or UI.F.BODY_B
    end

    setColor(gc, borderColor)
    gc:drawRect(x, y, w, h)

    setColor(gc, textColor)
    UI.setFont(gc, font)
    UI.drawCentered(gc, label, x, y + (h - font[3]) / 2 - 1, w, "top")

    if opts.desc then
        setColor(gc, opts.descColor or C.LABEL)
        UI.setFont(gc, opts.descFont or UI.F.SMALL)
        gc:drawString(opts.desc, x + 10, y + h - 4, "top")
    end
end

-- Draw a menu item list (vertical stack of buttons)
-- items: array of {label, desc?}
-- returns the y position after the last item
function UI.drawMenuList(gc, items, startX, startY, itemW, itemH, gap, selectedIdx, opts)
    opts = opts or {}
    gap = gap or 4
    local cy = startY
    for i, item in ipairs(items) do
        local isSel = (i == selectedIdx)
        UI.drawButton(gc, startX, cy, itemW, itemH, item.label, isSel, {
            desc = item.desc,
            selColor = opts.selColor,
            borderColor = opts.borderColor,
            textColor = opts.textColor,
            descColor = opts.descColor,
            font = opts.font,
            descFont = opts.descFont,
            selFont = opts.selFont,
        })
        cy = cy + itemH + gap
    end
    return cy
end

-- Draw a value selector row: label on left, value with arrows on right
-- Returns the value (unchanged — caller handles logic)
function UI.drawValueSelector(gc, x, y, w, h, label, valueStr, selected)
    if selected then
        setColor(gc, C.MENU_SEL)
        gc:fillRect(x, y, w, h)
    end

    setColor(gc, C.BLACK)
    UI.setFont(gc, UI.F.BODY)
    gc:drawString(label, x + 10, y + 3, "top")

    setColor(gc, C.MENU_TEXT)
    UI.setFont(gc, UI.F.BODY_B)
    local vw = gc:getStringWidth(valueStr)
    gc:drawString(valueStr, x + w - 55 - vw, y + 3, "top")

    setColor(gc, C.LABEL)
    UI.setFont(gc, {"sansserif", "r", 14})
    gc:drawString("◀", x + w - 50, y + 1, "top")
    gc:drawString("▶", x + w - 33, y + 1, "top")
end

-- Draw a simple popup menu (background panel + title + items)
-- items: array of {label}
function UI.drawPopupMenu(gc, items, selectedIdx, title, x, y, w, itemH, maxVisible, opts)
    opts = opts or {}
    local pad = opts.pad or 4
    local visible = math.min(#items, maxVisible or #items)
    local h = visible * (itemH + pad) + pad + 16  -- 16 for title
    x = x or (SW - w) / 2
    y = y or (GRAPH_BOT - h) / 2

    UI.drawPanel(gc, x, y, w, h, C.MENU_BG, C.MENU_BORDER)

    setColor(gc, C.MENU_TEXT)
    UI.setFont(gc, UI.F.TINY_B)
    local tw = gc:getStringWidth(title)
    gc:drawString(title, x + w/2 - tw/2, y + 4)

    UI.setFont(gc, UI.F.TINY)
    for i = 1, visible do
        local iy = y + pad + 16 + (i-1) * (itemH + pad)
        if i == selectedIdx then
            setColor(gc, C.MENU_SEL)
            gc:fillRect(x + pad, iy, w - pad*2, itemH)
        end
        setColor(gc, i == selectedIdx and C.BLACK or C.MENU_TEXT)
        gc:drawString(items[i], x + pad + 4, iy + 3)
    end
end

-- ============================================================
--  4.  INPUT  BUFFER  OBJECT
--      Encapsulates text input state: text, cursor, error, dirty flag
-- ============================================================

local InputBuffer = {}
InputBuffer.__index = InputBuffer

function InputBuffer.create()
    return setmetatable({
        text = "",
        cursor = 0,
        error = nil,
        dirty = false,
    }, InputBuffer)
end

function InputBuffer:insert(str)
    self.text = self.text:sub(1, self.cursor) .. str .. self.text:sub(self.cursor + 1)
    self.cursor = self.cursor + #str
    self.error = nil
    self.dirty = true
end

function InputBuffer:backspace()
    if self.cursor == 0 or self.text == "" then return end
    self.text = self.text:sub(1, self.cursor - 1) .. self.text:sub(self.cursor + 1)
    self.cursor = self.cursor - 1
    self.error = nil
    self.dirty = true
end

function InputBuffer:deleteForward()
    if self.cursor >= #self.text then return end
    self.text = self.text:sub(1, self.cursor) .. self.text:sub(self.cursor + 2)
    self.error = nil
    self.dirty = true
end

function InputBuffer:set(text)
    self.text = text
    self.cursor = #text
    self.error = nil
    self.dirty = true
end

function InputBuffer:moveLeft()
    self.cursor = math.max(0, self.cursor - 1)
end

function InputBuffer:moveRight()
    self.cursor = math.min(#self.text, self.cursor + 1)
end

function InputBuffer:clear()
    self.text = ""
    self.cursor = 0
    self.error = nil
    self.dirty = true
end

-- ============================================================
--  5.  UTILITY  FUNCTIONS
-- ============================================================

-- Generic value cycler for settings menus
local function cycleValue(current, values, direction)
    local idx = 1
    for i, v in ipairs(values) do
        if v == current then idx = i; break end
    end
    idx = idx + direction  -- direction: -1 (left) or +1 (right)
    if idx < 1 then idx = #values
    elseif idx > #values then idx = 1 end
    return values[idx]
end

-- Build settings table from menu state
local function buildSettingsFromMenu(menu)
    return {
        mode = menu.gameMode or "pvp",
        soldiersPerPlayer = menu.soldiersPerPlayer,
        obstacleDifficulty = menu.obstacleDifficulty,
        turnTimeSetting = menu.turnTimeSetting,
    }
end

-- Build settings table from a game object (for "Play Again")
local function buildSettingsFromGame(g)
    return {
        mode = g.mode,
        soldiersPerPlayer = g.soldiersPerPlayer,
        obstacleDifficulty = g.obstacleDifficulty,
        turnTimeSetting = g.turnTimeSetting,
    }
end

-- ============================================================
--  6.  MENU  DATA  CONFIG  (data-driven)
-- ============================================================

local MENU_MAIN_ITEMS = {
    {label = "New Game", action = "modeMenu"},
    {label = "Help",     action = "help"},
    {label = "Quit",     action = "quit"},
}

local MENU_MODE_ITEMS = {
    {label = "Pass & Play",    desc = "2 players, hot-seat", mode = "pvp"},
    {label = "vs AI (Easy)",   desc = "beginner opponent",   mode = "ai_easy"},
    {label = "vs AI (Medium)", desc = "smarter opponent",    mode = "ai_medium"},
    {label = "vs AI (Hard)",   desc = "expert challenge",    mode = "ai_hard"},
}

local MENU_SETTINGS_ITEMS = {
    {label = "Soldiers",    key = "soldiersPerPlayer", values = {1, 2, 3}},
    {label = "Obstacles",   key = "obstacleDifficulty", values = {"none", "easy", "medium", "hard"}},
    {label = "Time Limit",  key = "turnTimeSetting", values = {30, 60, 0}},
}

local MENU_SETTINGS_BUTTONS = {
    {label = "Start Game"},
    {label = "Back"},
}

-- Module-level state (declared early so all handlers can access them)
local menu = nil
local game = nil

local function gameToScreen(gx, gy)
    return ORIGIN_X + gx * SCALE, ORIGIN_Y - gy * SCALE
end

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi else return v end
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

local function lerpColor(hex1, hex2, t)
    local function ch(h, shift)
        return math.floor(h / shift) % 256
    end
    local r = math.floor(lerp(ch(hex1, 65536), ch(hex2, 65536), t))
    local g = math.floor(lerp(ch(hex1, 256),   ch(hex2, 256),   t))
    local b = math.floor(lerp(ch(hex1, 1),     ch(hex2, 1),     t))
    return r * 65536 + g * 256 + b
end

local function dist(x1, y1, x2, y2)
    local dx, dy = x1 - x2, y1 - y2
    return math.sqrt(dx*dx + dy*dy)
end



-- ============================================================
--  4.  MATH  PARSER
--      tokenizer → implicit-mult → unary-mark → shunting-yard → RPN eval
-- ============================================================

local TOK = { NUM=1, VAR=2, OP=3, FN=4, LP=5, RP=6, COMMA=7 }

local BUILTIN = {
    sin=math.sin, cos=math.cos, tan=math.tan,
    asin=math.asin, acos=math.acos, atan=math.atan,
    sqrt=math.sqrt, log=math.log10, ln=math.log,
    abs=math.abs, exp=math.exp,
}

local PREC = { ['+']=1, ['-']=1, ['*']=2, ['/']=2, ['^']=3, ['neg']=4, ['pos']=4 }
local RASSOC = { ['^']=true }

-- ---- tokenizer -------------------------------------------------

local function tokenize(s)
    local tokens, i = {}, 1
    while i <= #s do
        local ch = s:sub(i, i)
        if s:sub(i, i+1) == "π" then
            tokens[#tokens+1] = {type=TOK.NUM, val=math.pi}
            i = i + 2
        elseif ch == ' ' then
            i = i + 1
        elseif ch:match("[%d%.]") then
            local cap = s:match("^([%d%.]+)", i)
            local n = tonumber(cap)
            if not n then return nil, "bad number" end
            tokens[#tokens+1] = {type=TOK.NUM, val=n}
            i = i + #cap
        elseif ch:match("[a-zA-Z]") then
            local cap = s:match("^([a-zA-Z]+)", i)
            local lc = cap:lower()
            if lc == "pi" then
                tokens[#tokens+1] = {type=TOK.NUM, val=math.pi}
            elseif lc == "e" then
                tokens[#tokens+1] = {type=TOK.NUM, val=math.exp(1)}
            elseif BUILTIN[lc] then
                tokens[#tokens+1] = {type=TOK.FN, val=lc}
            elseif lc == "x" or lc == "y" then
                tokens[#tokens+1] = {type=TOK.VAR, val=lc}
            else
                return nil, "unknown: '" .. cap .. "'"
            end
            i = i + #cap
        elseif ch == '(' then
            tokens[#tokens+1] = {type=TOK.LP}
            i = i + 1
        elseif ch == ')' then
            tokens[#tokens+1] = {type=TOK.RP}
            i = i + 1
        elseif ch == ',' then
            tokens[#tokens+1] = {type=TOK.COMMA}
            i = i + 1
        elseif ch:match("[%+%-%*%/%^]") then
            tokens[#tokens+1] = {type=TOK.OP, val=ch}
            i = i + 1
        else
            return nil, "unexpected symbol '" .. ch .. "'"
        end
    end
    return tokens
end

-- ---- implicit multiplication ----------------------------------

local function implicitMult(tokens)
    if not tokens or #tokens == 0 then return tokens end
    local out = {tokens[1]}
    for i = 2, #tokens do
        local prev, curr = out[#out], tokens[i]
        local need = prev and (
            prev.type == TOK.NUM or prev.type == TOK.VAR or prev.type == TOK.RP
        ) and (
            curr.type == TOK.NUM or curr.type == TOK.VAR or
            curr.type == TOK.FN  or curr.type == TOK.LP
        )
        if need then
            out[#out+1] = {type=TOK.OP, val='*'}
        end
        out[#out+1] = curr
    end
    return out
end

-- ---- unary-mark ------------------------------------------------

local function markUnary(tokens)
    local prevType = nil
    for i, t in ipairs(tokens) do
        if t.type == TOK.OP and not t.unary then
            local isUnary = (i == 1) or
                (prevType == TOK.LP) or (prevType == TOK.OP) or
                (prevType == TOK.COMMA)
            if isUnary and (t.val == '-' or t.val == '+') then
                t.val   = t.val == '-' and 'neg' or 'pos'
                t.unary = true
            end
        end
        prevType = t.type
    end
    return tokens
end

-- ---- shunting-yard ---------------------------------------------

local function toRPN(tokens)
    local out, ops = {}, {}
    for _, t in ipairs(tokens) do
        if t.type == TOK.NUM or t.type == TOK.VAR then
            out[#out+1] = t
        elseif t.type == TOK.FN then
            ops[#ops+1] = t
        elseif t.type == TOK.COMMA then
            while #ops > 0 and ops[#ops].type ~= TOK.LP do
                out[#out+1] = table.remove(ops)
            end
            if #ops == 0 then return nil, "mismatched comma" end
        elseif t.type == TOK.OP then
            while #ops > 0 and ops[#ops].type == TOK.OP do
                local top = ops[#ops]
                local precTop = PREC[top.val] or 0
                local precCur = PREC[t.val] or 0
                if (not t.unary and not RASSOC[t.val] and precCur <= precTop) or
                   (t.unary and precCur < precTop) then
                    out[#out+1] = table.remove(ops)
                else
                    break
                end
            end
            ops[#ops+1] = t
        elseif t.type == TOK.LP then
            ops[#ops+1] = t
        elseif t.type == TOK.RP then
            while #ops > 0 and ops[#ops].type ~= TOK.LP do
                out[#out+1] = table.remove(ops)
            end
            if #ops == 0 then return nil, "mismatched parentheses" end
            table.remove(ops)
            if #ops > 0 and ops[#ops].type == TOK.FN then
                out[#out+1] = table.remove(ops)
            end
        end
    end
    while #ops > 0 do
        local top = table.remove(ops)
        if top.type == TOK.LP then return nil, "mismatched parentheses" end
        out[#out+1] = top
    end
    return out
end

-- ---- RPN evaluator  (nil-guarded) ------------------------------

local function evalRPN(rpn, x, y)
    local stack = {}
    local push = function(v) stack[#stack+1] = v end
    local pop  = function()
        if #stack == 0 then return nil end
        return table.remove(stack)
    end

    for _, t in ipairs(rpn) do
        if t.type == TOK.NUM then
            push(t.val)
        elseif t.type == TOK.VAR then
            if     t.val == 'x' then push(x)
            elseif t.val == 'y' then push(y or 0)
            else   return nil
            end
        elseif t.type == TOK.FN then
            local a = pop()
            if a == nil then return nil end
            local fn = BUILTIN[t.val]
            if fn then
                local r = fn(a)
                if r ~= r then return nil end
                push(r)
            else
                push(0)
            end
        elseif t.type == TOK.OP then
            if t.unary then
                local a = pop()
                if a == nil then return nil end
                push(t.val == 'neg' and -a or a)
            else
                local b = pop()
                local a = pop()
                if a == nil or b == nil then return nil end
                if     t.val == '+' then push(a + b)
                elseif t.val == '-' then push(a - b)
                elseif t.val == '*' then push(a * b)
                elseif t.val == '/' then
                    if b == 0 or b ~= b then push(nil)
                    else push(a / b) end
                elseif t.val == '^' then
                    local r = a ^ b
                    if r ~= r then push(nil) else push(r) end
                end
            end
        end
    end
    if #stack == 0 then return nil end
    return stack[1]
end

-- ---- compile  --------------------------------------------------

local function parse(str)
    if not str or str == "" then return nil, "empty" end
    local tokens, err = tokenize(str)
    if not tokens then return nil, err end
    tokens = implicitMult(tokens)
    tokens = markUnary(tokens)
    local rpn, err = toRPN(tokens)
    if not rpn then return nil, err end
    return rpn
end

-- ============================================================
--  5.  TRAJECTORY  COMPUTATION
--      y = f(x) + c,   c = playerY - f(playerX)
--      Adaptive step size → uniform screen-space point density.
-- ============================================================

local function computeTrajectory(rpn, startX, playerY)
    local fy = evalRPN(rpn, startX, 0)
    if fy == nil then return nil end
    if fy ~= fy or fy == math.huge or fy == -math.huge then return nil end
    local c = playerY - fy

    local points = {{startX, playerY}}
    local baseDx = (startX >= 0) and -STEP_SIZE or STEP_SIZE
    local dx = baseDx
    local x = startX + dx
    local count = 1
    local TARGET_PX = 2.0

    while count < MAX_TRAJ_STEPS and x >= WORLD_X_MIN and x <= WORLD_X_MAX do
        local fy2 = evalRPN(rpn, x, 0)
        if fy2 == nil then break end
        if fy2 ~= fy2 or fy2 == math.huge or fy2 == -math.huge then break end
        local y = fy2 + c
        if y ~= y or y == math.huge or y == -math.huge then break end
        if y < WORLD_Y_MIN - 1 or y > WORLD_Y_MAX + 1 then break end

        count = count + 1
        points[count] = {x, y}

        local prev = points[count - 1]
        local sx1, sy1 = gameToScreen(prev[1], prev[2])
        local sx2, sy2 = gameToScreen(x, y)
        local pxDist = math.sqrt((sx2 - sx1)^2 + (sy2 - sy1)^2)

        if pxDist > 0.1 then
            local factor = TARGET_PX / pxDist
            dx = dx * clamp(factor, 0.3, 3.0)
            if baseDx > 0 then dx = math.abs(dx)
            else dx = -math.abs(dx) end
        end

        x = x + dx
    end
    if count < 2 then return nil end
    return points, c
end

-- ============================================================
--  6.  COLLISION  DETECTION
--      point-to-segment distance → circle intersection
--      Supports soldiers AND obstacles
-- ============================================================

local function distPointToSegment(px, py, ax, ay, bx, by)
    local abx, aby = bx - ax, by - ay
    local len2 = abx*abx + aby*aby
    if len2 == 0 then
        local dx, dy = px - ax, py - ay
        return math.sqrt(dx*dx + dy*dy)
    end
    local t = ((px-ax)*abx + (py-ay)*aby) / len2
    t = clamp(t, 0, 1)
    local cx, cy = ax + t*abx, ay + t*aby
    local dx, dy = px - cx, py - cy
    return math.sqrt(dx*dx + dy*dy)
end

local function checkCollision(traj, target)
    if not traj or #traj < 2 then return nil end
    local tx, ty, tr = target[1], target[2], target[3]
    for i = 1, #traj - 1 do
        local ax, ay = traj[i][1], traj[i][2]
        local bx, by = traj[i+1][1], traj[i+1][2]
        if distPointToSegment(tx, ty, ax, ay, bx, by) < tr then
            return i, target
        end
    end
    return nil
end

-- check all soldiers (including friendly fire, but skip the firer)
local function checkAllSoldierCollisions(traj, players, skipPlayerIdx, skipSoldier)
    if not traj or #traj < 2 then return nil end
    local bestIdx, bestTarget = nil, nil
    for pi, player in ipairs(players) do
        for si, sol in ipairs(player.soldiers) do
            if sol.alive then
                -- skip the firing soldier
                if skipPlayerIdx and skipSoldier and pi == skipPlayerIdx and sol == skipSoldier then
                    -- skip: don't let the firer hit themselves
                else
                    local target = {sol.x, sol.y, HIT_RADIUS}
                    local hitIdx, hitTarget = checkCollision(traj, target)
                    if hitIdx then
                        if not bestIdx or hitIdx < bestIdx then
                            bestIdx = hitIdx
                            bestTarget = {x=sol.x, y=sol.y, playerIdx=pi, soldierIdx=si}
                        end
                    end
                end
            end
        end
    end
    return bestIdx, bestTarget
end

-- check all obstacles
local function checkObstacleCollisions(traj, obstacles)
    if not traj or #traj < 2 or not obstacles or #obstacles == 0 then return nil end
    local bestIdx, bestObs = nil, nil
    for _, obs in ipairs(obstacles) do
        local target = {obs.x, obs.y, obs.r}
        local searchFrom = 1
        while searchFrom < #traj do
            -- build sub-trajectory from the current search point
            local subTraj = {}
            for i = searchFrom, #traj do
                subTraj[#subTraj + 1] = traj[i]
            end
            if #subTraj < 2 then break end

            local hitIdx, _ = checkCollision(subTraj, target)
            if not hitIdx then break end

            local actualIdx = searchFrom + hitIdx - 1
            local hitPt = traj[actualIdx]

            -- check if hit point is inside a hole
            local inHole = false
            if obs.holes then
                for _, hole in ipairs(obs.holes) do
                    if dist(hitPt[1], hitPt[2], hole.x, hole.y) < hole.r then
                        inHole = true
                        break
                    end
                end
            end

            if not inHole then
                -- real collision found
                if not bestIdx or actualIdx < bestIdx then
                    bestIdx = actualIdx
                    bestObs = obs
                end
                break
            end

            -- hit point is inside a hole, skip past it and keep searching
            searchFrom = actualIdx + 1
        end
    end
    return bestIdx, bestObs
end

local function truncateTrajectory(traj, obstacles)
    if not traj or #traj < 2 or not obstacles or #obstacles == 0 then return traj, nil end
    local hitIdx, hitObs = checkObstacleCollisions(traj, obstacles)
    if not hitIdx then return traj, nil end
    local newTraj = {}
    for i = 1, hitIdx do
        newTraj[i] = traj[i]
    end
    return newTraj, hitObs
end

-- ============================================================
--  7.  OBSTACLE  GENERATION
-- ============================================================

local function generateObstacles(difficulty, players)
    local counts = { none=0, easy=2, medium=4, hard=6 }
    local minR = { none=0, easy=0.3, medium=0.4, hard=0.5 }
    local maxR = { none=0, easy=0.7, medium=1.0, hard=1.3 }

    local n = counts[difficulty] or 0
    if n == 0 then return {} end

    local obstacles = {}
    local attempts = 0

    while #obstacles < n and attempts < 200 do
        attempts = attempts + 1
        local r = minR[difficulty] + math.random() * (maxR[difficulty] - minR[difficulty])
        local x = WORLD_X_MIN + 2 + math.random() * (WORLD_X_MAX - WORLD_X_MIN - 4)
        local y = WORLD_Y_MIN + 1.5 + math.random() * (WORLD_Y_MAX - WORLD_Y_MIN - 3)

        -- must not overlap soldiers
        local tooClose = false
        for _, player in ipairs(players) do
            for _, sol in ipairs(player.soldiers) do
                if dist(x, y, sol.x, sol.y) < r + SOLDIER_RADIUS + 0.5 then
                    tooClose = true
                    break
                end
            end
            if tooClose then break end
        end

        -- must not overlap existing obstacles
        if not tooClose then
            for _, obs in ipairs(obstacles) do
                if dist(x, y, obs.x, obs.y) < r + obs.r + 0.3 then
                    tooClose = true
                    break
                end
            end
        end

        if not tooClose then
            obstacles[#obstacles + 1] = {x=x, y=y, r=r, holes={}}
        end
    end
    return obstacles
end

-- ============================================================
--  8.  AI  FUNCTION  LIBRARY  &  LOGIC
-- ============================================================

local AI_FUNCTIONS = {
    -- Easy
    { func="sin(x)",        diff="easy" },
    { func="cos(x)",        diff="easy" },
    { func="x/2",           diff="easy" },
    { func="2",             diff="easy" },
    { func="-2",            diff="easy" },
    { func="0.5x",          diff="easy" },
    { func="x",             diff="easy" },
    { func="-x",            diff="easy" },
    { func="sin(x)+1",      diff="easy" },
    { func="cos(x)-1",      diff="easy" },
    { func="2x",            diff="easy" },
    { func="-x/2",          diff="easy" },

    -- Medium
    { func="sin(x/2)*3",    diff="medium" },
    { func="cos(x/3)*4",    diff="medium" },
    { func="x^2/10",        diff="medium" },
    { func="sqrt(abs(x))",  diff="medium" },
    { func="sin(x)*cos(x)*3", diff="medium" },
    { func="exp(-abs(x)/5)*5", diff="medium" },
    { func="x^3/50",        diff="medium" },
    { func="sin(x/2)+cos(x)", diff="medium" },
    { func="abs(x)/2",      diff="medium" },
    { func="sin(x)*2",      diff="medium" },
    { func="cos(x/2)*3",    diff="medium" },
    { func="tan(x/8)*3",    diff="medium" },
    { func="x*sin(x/5)/2",  diff="medium" },
    { func="sin(x)+x/4",    diff="medium" },
    { func="cos(x)-x/4",    diff="medium" },

    -- Hard
    { func="sin(x/3)*cos(x/2)*5", diff="hard" },
    { func="exp(-x^2/20)*8", diff="hard" },
    { func="sin(sqrt(abs(x)))*4", diff="hard" },
    { func="x*sin(x/5)/2",  diff="hard" },
    { func="sin(x/2)*cos(x/3)*4", diff="hard" },
    { func="sqrt(abs(sin(x)))*5", diff="hard" },
    { func="sin(x/4)*5",    diff="hard" },
    { func="cos(x/3)*sin(x/2)*5", diff="hard" },
    { func="exp(-abs(x)/8)*sin(x)*6", diff="hard" },
    { func="x^2/20*sin(x/3)", diff="hard" },
    { func="sin(x/2)*3+cos(x)*2", diff="hard" },
    { func="abs(x/2)^0.5*3", diff="hard" },
}

local function getActiveSoldier(g)
    local player = g.players[g.turn]
    local idx = g.activeSoldier[g.turn]
    if idx < 1 or idx > #player.soldiers or
       not player.soldiers[idx].alive then
        for i, sol in ipairs(player.soldiers) do
            if sol.alive then g.activeSoldier[g.turn] = i; return sol end
        end
        return nil
    end
    return player.soldiers[idx]
end

local function getPlayerColor(playerIdx)
    return playerIdx == 1 and C.P1_FILL or C.P2_FILL
end

local function getPlayerRingColor(playerIdx)
    return playerIdx == 1 and C.P1_RING or C.P2_RING
end

local function aiScoreTrajectory(traj, players, obstacles, aiPlayerIdx, difficulty)
    if not traj or #traj < 2 then return -1000 end

    local score = 0

    -- Truncate trajectory at first obstacle (same as actual gameplay;
    -- Hard AI already benefits from hole-aware checkObstacleCollisions)
    local effTraj, hitObs = truncateTrajectory(traj, obstacles)
    if hitObs then
        local obsPenalty = {easy=100, medium=300, hard=500}
        score = score - (obsPenalty[difficulty] or 200)
    end

    -- Find the earliest enemy hit on the effective trajectory
    local bestHitIdx, bestHitPi = nil, nil
    for pi, player in ipairs(players) do
        if pi ~= aiPlayerIdx then
            for _, sol in ipairs(player.soldiers) do
                if sol.alive then
                    local target = {sol.x, sol.y, HIT_RADIUS}
                    local hitIdx, _ = checkCollision(effTraj, target)
                    if hitIdx and (not bestHitIdx or hitIdx < bestHitIdx) then
                        bestHitIdx = hitIdx
                        bestHitPi = pi
                    end
                end
            end
        end
    end

    if bestHitIdx then
        score = score + 1000 - bestHitIdx  -- earlier hit = better
        return score
    end

    -- check proximity to enemy soldiers (closer = better)
    local lastPt = effTraj[#effTraj]
    local bestProximity = math.huge
    for pi, player in ipairs(players) do
        if pi ~= aiPlayerIdx then
            for _, sol in ipairs(player.soldiers) do
                if sol.alive then
                    for _, pt in ipairs(effTraj) do
                        local d = dist(pt[1], pt[2], sol.x, sol.y)
                        if d < bestProximity then
                            bestProximity = d
                        end
                    end
                end
            end
        end
    end
    if bestProximity < math.huge then
        score = score + math.max(0, (5 - bestProximity) * 40)
    end

    -- penalty for hitting own soldiers
    for _, sol in ipairs(players[aiPlayerIdx].soldiers) do
        if sol.alive then
            local target = {sol.x, sol.y, HIT_RADIUS}
            local hitIdx, _ = checkCollision(effTraj, target)
            if hitIdx then
                score = score - 500
            end
        end
    end

    -- bonus for trajectory staying in bounds
    if lastPt[1] > WORLD_X_MIN + 0.5 and lastPt[1] < WORLD_X_MAX - 0.5 and
       lastPt[2] > WORLD_Y_MIN + 0.5 and lastPt[2] < WORLD_Y_MAX - 0.5 then
        score = score + 10
    end

    return score
end

local function aiChooseFunction(g)
    local aiPlayer = g.players[g.turn]

    -- pick candidate functions based on difficulty
    local pool = {}
    for _, entry in ipairs(AI_FUNCTIONS) do
        if g.mode == "ai_easy" then
            if entry.diff == "easy" then pool[#pool+1] = entry end
        elseif g.mode == "ai_medium" then
            if entry.diff == "easy" or entry.diff == "medium" then pool[#pool+1] = entry end
        else
            pool[#pool+1] = entry
        end
    end

    -- shuffle and pick up to 12 candidates
    local nCandidates = math.min(12, #pool)
    for i = 1, nCandidates do
        local idx = math.random(i, #pool)
        pool[i], pool[idx] = pool[idx], pool[i]
    end

    -- AI must use the currently active soldier (same rule as human)
    local sol = getActiveSoldier(g)
    if not sol then
        -- fallback: pick any alive soldier
        for _, s in ipairs(aiPlayer.soldiers) do
            if s.alive then sol = s; break end
        end
    end
    if not sol then return end

    local bestScore = -math.huge
    local bestFunc = nil

    -- try each candidate with the active soldier only
    for i = 1, nCandidates do
        local candidate = pool[i]
        local rpn = parse(candidate.func)
        if rpn then
            local traj = computeTrajectory(rpn, sol.x, sol.y)
            if traj then
                local diff = g.mode:match("ai_(%w+)") or "easy"
                local s = aiScoreTrajectory(traj, g.players, g.obstacles, g.turn, diff)
                if s > bestScore then
                    bestScore = s
                    bestFunc = candidate.func
                end
            end
        end
    end

    -- fallback
    if not bestFunc then
        bestFunc = "sin(x)"
    end

    g.aiChosenFunc = bestFunc
    g.aiChosenSoldier = sol
end

-- ============================================================
--  9.  GAME  STATE  &  LOGIC
-- ============================================================

local function tooCloseToOthers(x, y, existing, minDist)
    for _, sol in ipairs(existing) do
        local dx = x - sol.x
        local dy = y - sol.y
        if dx * dx + dy * dy < minDist * minDist then
            return true
        end
    end
    return false
end

local Game = {}

function Game.create(settings)
    settings = settings or {}
    local mode = settings.mode or "pvp"
    local soldiersPerPlayer = clamp(settings.soldiersPerPlayer or 2, 1, 3)
    local obstacleDifficulty = settings.obstacleDifficulty or "medium"
    local turnTimeSetting = settings.turnTimeSetting or 60  -- 0 = unlimited

    local MIN_SOLDIER_DISTANCE = 1.5  -- minimum world-unit distance between same-team soldiers

    -- generate players
    local players = {}
    for p = 1, 2 do
        local side = (p == 1) and -1 or 1
        local soldiers = {}
        for i = 1, soldiersPerPlayer do
            local sx, sy
            local attempts = 0
            repeat
                sx = side * (4 + math.random() * 4.5)
                sy = (WORLD_Y_MIN + 1.2) + math.random() * (WORLD_Y_MAX - WORLD_Y_MIN - 2.4)
                attempts = attempts + 1
            until attempts > 100 or not tooCloseToOthers(sx, sy, soldiers, MIN_SOLDIER_DISTANCE)
            soldiers[i] = {x=sx, y=sy, alive=true}
        end
        local ptype = (p == 1) and "human" or
            (mode == "ai_easy" or mode == "ai_medium" or mode == "ai_hard") and "ai" or "human"
        players[p] = {
            type = ptype,
            soldiers = soldiers,
        }
    end

    local obstacles = generateObstacles(obstacleDifficulty, players)

    local g = {
        phase = "playing",
        gamePhase = "input",
        winner = nil,

        -- Settings (preserved for restart)
        mode = mode,
        soldiersPerPlayer = soldiersPerPlayer,
        obstacleDifficulty = obstacleDifficulty,
        turnTimeSetting = turnTimeSetting,

        players = players,
        obstacles = obstacles,
        turn = 1,
        activeSoldier = {1, 1},

        -- Input
        inputBuf = InputBuffer.create(),
        previewRPN = nil,
        previewTraj = nil,
        previewTimer = 0,

        -- Timer
        turnStartMs = 0,
        turnTimeLeft = turnTimeSetting,
        timerPaused = false,

        -- Trajectory
        trajectory = nil,
        trajectoryLen = 0,
        animIdx = 0,
        obstacleHit = nil,
        anySoldierHit = false,
        firingPlayerIdx = nil,
        firingSoldier = nil,

        -- Effects
        hitResult = nil,
        explosionActive = false,
        explosionTimer = 0,
        explosionX = 0,
        explosionY = 0,
        flashActive = false,
        flashTimer = 0,

        -- Messages
        message = nil,
        messageTimer = 0,
        messageX = 0,
        messageY = 0,

        -- Particles
        particles = {},

        -- Resolve
        resolveTimer = 0,
        gameoverPending = false,
        gameoverIdx = 1,

        -- Template / History menus
        showTemplateMenu = false,
        templateMenuIdx = 1,
        showHistory = false,
        historyIdx = 1,
        history = {},

        -- AI
        aiThinkTimer = 0,
        aiChosenFunc = nil,
        aiChosenSoldier = nil,

        -- Shot details
        shotHistory = {},
        showDetails = false,
        firingEquation = nil,
        detailsScroll = 0,
    }

    g.turnStartMs = timer.getMilliSecCounter()
    return g
end

-- count alive soldiers for a player
local function countAlive(player)
    local n = 0
    for _, sol in ipairs(player.soldiers) do
        if sol.alive then n = n + 1 end
    end
    return n
end

local function findSoldierOwner(g, soldier)
    for pi, player in ipairs(g.players) do
        for si, sol in ipairs(player.soldiers) do
            if sol == soldier then return pi, si end
        end
    end
    return nil, nil
end

function Game.nextTurn(g)
    -- auto-advance the current player's active soldier for next time
    local curPlayer = g.players[g.turn]
    local idx = g.activeSoldier[g.turn]
    local startIdx = idx
    repeat
        idx = idx + 1
        if idx > #curPlayer.soldiers then
            idx = 1
        end
    until curPlayer.soldiers[idx].alive or idx == startIdx
    g.activeSoldier[g.turn] = idx

    -- advance to next player with alive soldiers
    local startTurn = g.turn
    repeat
        g.turn = g.turn == 1 and 2 or 1
    until countAlive(g.players[g.turn]) > 0 or g.turn == startTurn

    g.gamePhase = "input"
    g.inputBuf:clear()
    g.previewRPN = nil
    g.previewTraj = nil
    g.trajectory = nil
    g.trajectoryLen = 0
    g.animIdx = 0
    g.hitResult = nil
    g.explosionActive = false
    g.flashActive = false
    g.message = nil
    g.messageTimer = 0
    g.resolveTimer = 0
    g.gameoverPending = false
    g.particles = {}
    g.showTemplateMenu = false
    g.showHistory = false
    g.aiThinkTimer = 0
    g.aiChosenFunc = nil
    g.aiChosenSoldier = nil
    g.turnStartMs = timer.getMilliSecCounter()
    g.turnTimeLeft = g.turnTimeSetting
    g.timerPaused = false
end

-- ============================================================
--  10.  TEMPLATE  MENU  DATA
-- ============================================================

local TEMPLATES = {
    {label="sin(",   insert="sin("},
    {label="cos(",   insert="cos("},
    {label="tan(",   insert="tan("},
    {label="sqrt(",  insert="sqrt("},
    {label="log(",   insert="log("},
    {label="ln(",    insert="ln("},
    {label="abs(",   insert="abs("},
    {label="exp(",   insert="exp("},
    {label="asin(",  insert="asin("},
    {label="acos(",  insert="acos("},
    {label="atan(",  insert="atan("},
    {label="pi",     insert="pi"},
    {label="e",      insert="e"},
    {label="^",      insert="^"},
}

-- ============================================================
--  11.  RENDERING  —  MENUS
-- ============================================================

local function drawMainMenu(gc, menu)
    UI.drawPanel(gc, 0, 0, SW, SH, C.BG)

    UI.drawTitle(gc, "GRAPHWAR", 4, {"sansserif", "b", 24})

    setColor(gc, C.LABEL)
    UI.setFont(gc, UI.F.BODY)
    UI.drawCentered(gc, "Artillery Function Duel", 0, 36, SW, "top")

    UI.drawMenuList(gc, MENU_MAIN_ITEMS, SW/2 - 80, 98, 160, 30, 6, menu.menuIdx, {
        font = {"sansserif", "r", 12},
        selFont = {"sansserif", "b", 12},
    })

    UI.drawHint(gc, "[▲▼] navigate   [enter] select")
end

local function drawModeMenu(gc, menu)
    UI.drawPanel(gc, 0, 0, SW, SH, C.BG)

    UI.drawTitle(gc, "SELECT MODE", 2)

    UI.drawMenuList(gc, MENU_MODE_ITEMS, SW/2 - 130, 55, 260, 26, 4, menu.menuIdx, {
        textColor = C.BLACK,
        descColor = C.LABEL,
        font = UI.F.BODY,
        descFont = UI.F.SMALL,
        selFont = UI.F.BODY_B,
    })

    UI.drawHint(gc, "[▲▼] navigate   [enter] select   [esc] back")
end

local function drawSettingsMenu(gc, menu)
    UI.drawPanel(gc, 0, 0, SW, SH, C.BG)

    UI.drawTitle(gc, "SETTINGS", 2)

    local startY = 40
    local itemH = 30
    local itemW = 280
    local itemX = SW/2 - itemW/2

    for i, s in ipairs(MENU_SETTINGS_ITEMS) do
        local iy = startY + (i-1) * itemH

        local val = menu[s.key]
        local valStr = tostring(val)
        if s.key == "turnTimeSetting" then
            if val == 0 then valStr = "Unlimited"
            else valStr = val .. "s" end
        end

        UI.drawValueSelector(gc, itemX, iy, itemW, 26, s.label, valStr, i == menu.settingsIdx)
    end

    local btnY = startY + #MENU_SETTINGS_ITEMS * itemH + 6

    for i, btn in ipairs(MENU_SETTINGS_BUTTONS) do
        local iy = btnY + (i-1) * 28
        local isSelected = menu.settingsIdx == #MENU_SETTINGS_ITEMS + i
        UI.drawButton(gc, SW/2 - 80, iy, 160, 24, btn.label, isSelected, {
            font = {"sansserif", "r", 12},
            selFont = {"sansserif", "b", 12},
        })
    end

    UI.drawHint(gc, "[▲▼] nav  [◀▶] change  [enter] select  [esc] back")
end

local function drawHelpPage(gc)
    UI.drawPanel(gc, 0, 0, SW, SH, C.BG)

    UI.drawTitle(gc, "HOW TO PLAY", 2)

    local helpLines = {
        {title="Objective", body="Destroy enemy soldiers by firing math function trajectories."},
        {title="Controls", body="Type f(x) on keypad, press [enter] to fire.  [h] for help."},
        {title="Functions", body="sin cos tan sqrt log ln abs exp  pi e  x  + - * / ^ ( )"},
        {title="Aiming", body="y = f(x) is shifted vertically to pass through your soldier."},
        {title="History", body="[up] or [down] to browse and reuse previous expressions."},
        {title="Templates", body="[tab] to open a grid of common function templates."},
        {title="Shortcuts", body="[enter] fire  [tab] tmpl  [esc] quit  [up/down] hist  [L/R] cursor"},
    }

    local y = 36
    for _, line in ipairs(helpLines) do
        setColor(gc, C.BLACK)
        UI.setFont(gc, UI.F.BODY_B)
        gc:drawString(line.title, 8, y, "top")
        setColor(gc, C.LABEL)
        UI.setFont(gc, UI.F.TINY)
        gc:drawString(line.body, 8, y + 12, "top")
        y = y + 23
    end

    UI.drawHint(gc, "[esc] back to menu   [h] in-game for help")
end

-- ============================================================
--  12.  RENDERING  —  GAME
-- ============================================================

local function drawGrid(gc)
    local syMin, syMax = GRAPH_TOP, GRAPH_BOT

    setColor(gc, C.GRID_MIN)
    for x = WORLD_X_MIN, WORLD_X_MAX, 0.5 do
        local sx = ORIGIN_X + x * SCALE
        if sx >= 0 and sx <= SW then
            gc:drawLine(sx, syMin, sx, syMax)
        end
    end
    for y = WORLD_Y_MIN, WORLD_Y_MAX, 0.5 do
        local sy = ORIGIN_Y - y * SCALE
        if sy >= syMin and sy <= syMax then
            gc:drawLine(0, sy, SW, sy)
        end
    end

    setColor(gc, C.GRID_MAJ)
    for x = WORLD_X_MIN, WORLD_X_MAX, 1 do
        local sx = ORIGIN_X + x * SCALE
        if sx >= 0 and sx <= SW then
            gc:drawLine(sx, syMin, sx, syMax)
        end
    end
    for y = WORLD_Y_MIN, WORLD_Y_MAX, 1 do
        local sy = ORIGIN_Y - y * SCALE
        if sy >= syMin and sy <= syMax then
            gc:drawLine(0, sy, SW, sy)
        end
    end
end

local function drawAxes(gc)
    local ox, oy = ORIGIN_X, ORIGIN_Y

    setColor(gc, C.AXIS)
    gc:setPen("thin", "smooth")
    gc:drawLine(0, oy, SW, oy)
    gc:drawLine(ox, GRAPH_TOP, ox, GRAPH_BOT)

    setColor(gc, C.LABEL)
    UI.setFont(gc, UI.F.SMALL)
    for x = -10, 10, 1 do
        if x ~= 0 then
            local sx = ORIGIN_X + x * SCALE
            if sx > 5 and sx < SW - 5 then
                gc:drawLine(sx, oy - 3, sx, oy + 3)
                local label = tostring(x)
                local lw = gc:getStringWidth(label)
                gc:drawString(label, sx - lw/2, oy + 5)
            end
        end
    end
    for y = -5, 5, 1 do
        if y ~= 0 then
            local sy = ORIGIN_Y - y * SCALE
            if sy > GRAPH_TOP + 5 and sy < GRAPH_BOT - 5 then
                gc:drawLine(ox - 3, sy, ox + 3, sy)
                local label = tostring(y)
                gc:drawString(label, ox - 5 - gc:getStringWidth(label), sy - 4)
            end
        end
    end
    UI.setFont(gc, UI.F.BODY)
end

local function drawObstacles(gc, g)
    if not g.obstacles or #g.obstacles == 0 then return end
    for _, obs in ipairs(g.obstacles) do
        local sx, sy = gameToScreen(obs.x, obs.y)
        local r = obs.r * SCALE
        setColor(gc, C.OBS_FILL)
        gc:fillArc(sx - r, sy - r, r * 2, r * 2, 0, 360)
        setColor(gc, C.OBS_BORDER)
        gc:setPen("thin", "smooth")
        gc:drawArc(sx - r, sy - r, r * 2, r * 2, 0, 360)

        -- draw holes (cutouts where projectiles hit)
        if obs.holes then
            for _, hole in ipairs(obs.holes) do
                local hx = ORIGIN_X + hole.x * SCALE
                local hy = ORIGIN_Y - hole.y * SCALE
                local hr = hole.r * SCALE
                setColor(gc, C.GRID_BG)
                gc:fillArc(hx - hr, hy - hr, hr * 2, hr * 2, 0, 360)
                local hr2 = hr * hr
                local wxLo = hole.x - hole.r
                local wxHi = hole.x + hole.r
                local wyLo = hole.y - hole.r
                local wyHi = hole.y + hole.r

                -- minor grid (0.5 spacing) — integer-indexed loop avoids float accumulation
                setColor(gc, C.GRID_MIN)
                local iStart = math.ceil(wxLo / 0.5)
                local iEnd = math.floor(wxHi / 0.5)
                for i = iStart, iEnd do
                    local x = i * 0.5
                    if x >= WORLD_X_MIN and x <= WORLD_X_MAX then
                        local sx = ORIGIN_X + x * SCALE
                        local dx = sx - hx
                        local dy = math.sqrt(math.max(0, hr2 - dx * dx))
                        gc:drawLine(sx, math.max(GRAPH_TOP, hy - dy), sx, math.min(GRAPH_BOT, hy + dy))
                    end
                end
                iStart = math.ceil(wyLo / 0.5)
                iEnd = math.floor(wyHi / 0.5)
                for i = iStart, iEnd do
                    local y = i * 0.5
                    if y >= WORLD_Y_MIN and y <= WORLD_Y_MAX then
                        local sy = ORIGIN_Y - y * SCALE
                        local dy = sy - hy
                        local dx = math.sqrt(math.max(0, hr2 - dy * dy))
                        gc:drawLine(math.max(0, hx - dx), sy, math.min(SW, hx + dx), sy)
                    end
                end

                -- major grid (1 spacing)
                setColor(gc, C.GRID_MAJ)
                for x = math.ceil(wxLo), math.floor(wxHi) do
                    if x >= WORLD_X_MIN and x <= WORLD_X_MAX then
                        local sx = ORIGIN_X + x * SCALE
                        local dx = sx - hx
                        local dy = math.sqrt(math.max(0, hr2 - dx * dx))
                        gc:drawLine(sx, math.max(GRAPH_TOP, hy - dy), sx, math.min(GRAPH_BOT, hy + dy))
                    end
                end
                for y = math.ceil(wyLo), math.floor(wyHi) do
                    if y >= WORLD_Y_MIN and y <= WORLD_Y_MAX then
                        local sy = ORIGIN_Y - y * SCALE
                        local dy = sy - hy
                        local dx = math.sqrt(math.max(0, hr2 - dy * dy))
                        gc:drawLine(math.max(0, hx - dx), sy, math.min(SW, hx + dx), sy)
                    end
                end

                -- redraw axis lines that intersect the hole
                setColor(gc, C.AXIS)
                gc:setPen("thin", "smooth")
                if math.abs(ORIGIN_Y - hy) < hr then
                    local halfChord = math.sqrt(math.max(0, hr2 - (ORIGIN_Y - hy)^2))
                    gc:drawLine(math.max(0, hx - halfChord), ORIGIN_Y,
                        math.min(SW, hx + halfChord), ORIGIN_Y)
                end
                if math.abs(ORIGIN_X - hx) < hr then
                    local halfChord = math.sqrt(math.max(0, hr2 - (ORIGIN_X - hx)^2))
                    gc:drawLine(ORIGIN_X, math.max(GRAPH_TOP, hy - halfChord),
                        ORIGIN_X, math.min(GRAPH_BOT, hy + halfChord))
                end

                -- redraw axis tick marks and labels inside the hole
                setColor(gc, C.LABEL)
                UI.setFont(gc, UI.F.SMALL)
                if math.abs(ORIGIN_Y - hy) < hr then
                    local halfChord = math.sqrt(math.max(0, hr2 - (ORIGIN_Y - hy)^2))
                    local txLo = (hx - halfChord - ORIGIN_X) / SCALE
                    local txHi = (hx + halfChord - ORIGIN_X) / SCALE
                    for xTick = math.max(-10, math.ceil(txLo)), math.min(10, math.floor(txHi)) do
                        if xTick ~= 0 then
                            local sx = ORIGIN_X + xTick * SCALE
                            if sx > 5 and sx < SW - 5 then
                                gc:drawLine(sx, ORIGIN_Y - 3, sx, ORIGIN_Y + 3)
                                local label = tostring(xTick)
                                gc:drawString(label, sx - gc:getStringWidth(label) / 2, ORIGIN_Y + 5)
                            end
                        end
                    end
                end
                if math.abs(ORIGIN_X - hx) < hr then
                    local halfChord = math.sqrt(math.max(0, hr2 - (ORIGIN_X - hx)^2))
                    local tyLo = (ORIGIN_Y - hy - halfChord) / SCALE
                    local tyHi = (ORIGIN_Y - hy + halfChord) / SCALE
                    for yTick = math.max(-5, math.ceil(tyLo)), math.min(5, math.floor(tyHi)) do
                        if yTick ~= 0 then
                            local sy = ORIGIN_Y - yTick * SCALE
                            if sy > GRAPH_TOP + 5 and sy < GRAPH_BOT - 5 then
                                gc:drawLine(ORIGIN_X - 3, sy, ORIGIN_X + 3, sy)
                                local label = tostring(yTick)
                                gc:drawString(label, ORIGIN_X - 5 - gc:getStringWidth(label), sy - 4)
                            end
                        end
                    end
                end
                UI.setFont(gc, UI.F.BODY)
            end
        end
    end
end

local function drawSoldier(gc, playerIdx, sol, isActive)
    local sx, sy = gameToScreen(sol.x, sol.y)
    if not sol.alive then return end

    local r = SOLDIER_RADIUS * SCALE
    local fillColor = getPlayerColor(playerIdx)
    local ringColor = getPlayerRingColor(playerIdx)

    if isActive then
        local ms = timer.getMilliSecCounter()
        local phase = (ms % 1000) / 1000
        local ringR = r + 2 + math.sin(phase * math.pi * 2) * 2
        local bright = (math.sin(phase * math.pi * 2) + 1) / 2
        setColor(gc, lerpColor(fillColor, ringColor, bright))
        gc:setPen("thin", "smooth")
        gc:drawArc(sx - ringR, sy - ringR, ringR * 2, ringR * 2, 0, 360)
    end

    setColor(gc, fillColor)
    gc:setPen("thin", "smooth")
    if playerIdx == 1 then
        gc:fillArc(sx - r, sy - r, r * 2, r * 2, 30, 300)
    else
        gc:fillArc(sx - r, sy - r, r * 2, r * 2, 210, 300)
    end
end

local function drawDeadSoldier(gc, sol)
    local sx, sy = gameToScreen(sol.x, sol.y)
    local r = SOLDIER_RADIUS * SCALE * 0.8
    setColor(gc, C.DEAD)
    gc:setPen("thin", "smooth")
    gc:drawLine(sx - r, sy - r, sx + r, sy + r)
    gc:drawLine(sx + r, sy - r, sx - r, sy + r)
end

local function drawTrajectory(gc, g)
    if not g.trajectory or g.animIdx <= 0 then return end
    setColor(gc, C.TRAJ)
    gc:setPen("thin", "smooth")
    local maxIdx = math.min(g.animIdx, g.trajectoryLen)
    if maxIdx < 2 then return end

    local coords = {}
    for i = 1, maxIdx do
        local p = g.trajectory[i]
        local sx, sy = gameToScreen(p[1], p[2])
        coords[#coords + 1] = sx
        coords[#coords + 1] = sy
    end
    gc:drawPolyLine(coords)
end

local function drawDottedPreview(gc, g)
    if not g.previewTraj or g.phase ~= "playing" or g.gamePhase ~= "input" then return end
    local traj = g.previewTraj
    if not traj or #traj < 2 then return end

    setColor(gc, C.PREVIEW)
    gc:setPen("thin", "smooth")
    for i = 1, #traj, 2 do
        local sx, sy = gameToScreen(traj[i][1], traj[i][2])
        gc:fillRect(sx - 1, sy - 1, 2, 2)
    end
end

local function drawHUDInfo(gc, g)
    -- timer + turn: top-left, stacked vertically, clear of axis labels
    local timeStr
    if g.turnTimeSetting == 0 then
        timeStr = "P" .. g.turn .. "  --s"
    else
        local timeLeft = math.max(0, math.ceil(g.turnTimeLeft))
        timeStr = "P" .. g.turn .. "  " .. timeLeft .. "s"
    end
    local player = g.players[g.turn]
    local turnLabel = (player.type == "ai") and "AI Turn" or "Player " .. g.turn

    UI.setFont(gc, UI.F.SMALL_B)
    setColor(gc, getPlayerColor(g.turn))
    gc:drawString(turnLabel, 4, 4, "top")

    UI.setFont(gc, UI.F.TINY)
    setColor(gc, C.LABEL)
    gc:drawString(timeStr, 4, 14, "top")

    -- scores: top-right, alive soldier count
    local alive1 = countAlive(g.players[1])
    local alive2 = countAlive(g.players[2])
    local scoreStr = alive1 .. " vs " .. alive2
    UI.setFont(gc, UI.F.TINY)
    setColor(gc, C.LABEL)
    local sw = gc:getStringWidth(scoreStr)
    gc:drawString(scoreStr, SW - 4 - sw, 4, "top")
end

local function drawInputBar(gc, g)
    if g.phase ~= "playing" then return end
    local iy = GRAPH_BOT

    setColor(gc, 0xEEEEEE)
    gc:fillRect(0, iy, SW, INPUT_H)
    setColor(gc, 0x999999)
    gc:drawLine(0, iy, SW, iy)
    setColor(gc, 0xCCCCCC)
    gc:drawLine(0, iy + INPUT_H - 1, SW, iy + INPUT_H - 1)

    if g.gamePhase ~= "input" then return end

    -- AI thinking indicator
    if g.players[g.turn].type == "ai" then
        setColor(gc, C.AI_THINK)
        UI.setFont(gc, UI.F.SMALL)
        gc:drawString("AI is thinking...", 6, iy + 9, "middle")
        return
    end

    -- "f(x) =" label
    setColor(gc, 0x444444)
    UI.setFont(gc, UI.F.SMALL)
    gc:drawString("f(x) =", 4, iy + 9, "middle")

    local promptW = gc:getStringWidth("f(x) =") + 10

    setColor(gc, 0xFFFFFF)
    gc:fillRect(promptW - 2, iy + 2, SW - promptW - 4, 14)
    setColor(gc, 0xBBBBBB)
    gc:drawRect(promptW - 2, iy + 2, SW - promptW - 4, 14)

    if g.inputBuf.text == "" then
        setColor(gc, 0xBBBBBB)
        UI.setFont(gc, UI.F.SMALL)
        gc:drawString("type expression...", promptW + 2, iy + 9, "middle")
    else
        setColor(gc, 0x000000)
        UI.setFont(gc, UI.F.SMALL)
        gc:drawString(g.inputBuf.text, promptW + 2, iy + 9, "middle")
    end

    if g.inputBuf.error then
        setColor(gc, 0xBB0000)
        UI.setFont(gc, UI.F.TINY)
        gc:drawString("err: " .. g.inputBuf.error, 4, iy + 22, "middle")
    end

    if g.inputBuf.text ~= "" then
        local ms = timer.getMilliSecCounter()
        if (ms % 800) < 400 then
            setColor(gc, C.CURSOR)
            local cursorX = promptW + 2 + gc:getStringWidth(g.inputBuf.text:sub(1, g.inputBuf.cursor))
            gc:drawLine(cursorX, iy + 4, cursorX, iy + 14)
        end
    end

    if g.shotHistory and #g.shotHistory > 0 then
        setColor(gc, 0x888888)
        UI.setFont(gc, UI.F.TINY)
        local tw = gc:getStringWidth("[d] details")
        gc:drawString("[d] details", SW - tw - 4, iy + INPUT_H - 13, "top")
    end
end

local function drawTemplateMenu(gc, g)
    if not g.showTemplateMenu then return end
    local cols = 4
    local cellW = 65
    local cellH = 22
    local pad = 4
    local rows = math.ceil(#TEMPLATES / cols)
    local menuW = cols * (cellW + pad) + pad
    local menuH = rows * (cellH + pad) + pad + 16
    local mx = (SW - menuW) / 2
    local my = (GRAPH_BOT - menuH) / 2

    UI.drawPanel(gc, mx, my, menuW, menuH, C.MENU_BG, C.MENU_BORDER)

    setColor(gc, C.MENU_TEXT)
    UI.setFont(gc, UI.F.TINY_B)
    UI.drawCentered(gc, "TEMPLATES  (tab to close)", mx, my + 4, menuW, "top")

    UI.setFont(gc, UI.F.TINY)
    for i, tmpl in ipairs(TEMPLATES) do
        local row = math.floor((i - 1) / cols)
        local col = (i - 1) % cols
        local bx = mx + pad + col * (cellW + pad)
        local by = my + pad + 16 + row * (cellH + pad)

        local isSel = (i == g.templateMenuIdx)
        if isSel then
            setColor(gc, C.MENU_SEL)
            gc:fillRect(bx, by, cellW, cellH)
        end
        setColor(gc, isSel and C.BLACK or C.MENU_TEXT)
        gc:drawRect(bx, by, cellW, cellH)
        UI.drawCentered(gc, tmpl.label, bx, by + 4, cellW, "top")
    end
end

local function drawHistoryMenu(gc, g)
    if not g.showHistory then return end
    local items = g.history
    if #items == 0 then
        g.showHistory = false
        return
    end

    UI.drawPopupMenu(gc, items, g.historyIdx, "HISTORY  (up/down, enter)",
        nil, nil, 260, 20, 6, {pad = 4})
end

local function drawDetailsPanel(gc, g)
    if not g.showDetails then return end

    local pw, ph = 290, 200
    local px = (SW - pw) / 2
    local py = (SH - ph) / 2 - 17
    local maxVisible = 12

    UI.drawPanel(gc, px, py, pw, ph, C.MENU_BG, C.MENU_BORDER)

    setColor(gc, C.BLACK)
    UI.setFont(gc, UI.F.BODY_B)
    UI.drawCentered(gc, "SHOT DETAILS", px, py + 4, pw, "top")

    UI.setFont(gc, UI.F.TINY_B)
    setColor(gc, C.LABEL)
    gc:drawString("   # P  Equation                  Angle  Result", px + 6, py + 20)

    local shots = g.shotHistory
    if #shots == 0 then
        setColor(gc, C.LABEL)
        UI.setFont(gc, UI.F.TINY)
        UI.drawCentered(gc, "(no shots yet)", px, py + 60, pw, "top")
    else
        local startIdx = math.max(1, #shots - g.detailsScroll - maxVisible + 1)
        local endIdx = math.min(#shots, startIdx + maxVisible - 1)
        local iy = py + 32
        UI.setFont(gc, UI.F.TINY)
        for i = startIdx, endIdx do
            local s = shots[i]
            local numStr = tostring(i)
            local playerStr = "P" .. s.player
            local funcStr = s.func
            local angleStr = string.format("%.0f", s.angle)
            local resultStr = s.result

            local resultCol = C.LABEL
            if resultStr == "hit" then
                resultCol = 0x228B22
            elseif resultStr == "team kill" then
                resultCol = 0xCC0000
            elseif resultStr == "miss" then
                resultCol = 0x888888
            elseif resultStr == "obstacle" then
                resultCol = 0xCC8800
            end

            setColor(gc, C.BLACK)
            local prefix = string.format("%3s %s %-20s %4s ",
                numStr, playerStr, funcStr, angleStr)
            gc:drawString(prefix, px + 6, iy)
            local prefixW = gc:getStringWidth(prefix)
            setColor(gc, resultCol)
            gc:drawString(resultStr, px + 6 + prefixW, iy)
            iy = iy + 14
        end
    end

    -- page info & close
    local totalPages = math.max(1, math.ceil(#shots / maxVisible))
    local curPage = math.floor(g.detailsScroll / maxVisible) + 1
    local pageStr = "Page " .. curPage .. " / " .. totalPages

    setColor(gc, C.LABEL)
    UI.setFont(gc, UI.F.TINY)
    local pageW = gc:getStringWidth(pageStr)
    gc:drawString(pageStr, px + pw - 6 - pageW, py + ph - 27, "top")
    local closeStr = "[d] close"
    local closeW = gc:getStringWidth(closeStr)
    gc:drawString(closeStr, px + pw - 6 - closeW, py + ph - 17, "top")

    -- page-flip buttons (right corner)
    if g.detailsScroll > 0 then
        local btnW = 50
        local bx = px + pw - btnW - 8
        UI.setFont(gc, UI.F.TINY_B)
        setColor(gc, C.MENU_BORDER)
        gc:fillRect(bx, py + 20, btnW, 14)
        setColor(gc, C.BG)
        local tw = gc:getStringWidth("Pg Up")
        gc:drawString("Pg Up", bx + (btnW - tw) / 2, py + 21, "top")
    end
    if g.detailsScroll < math.max(0, #shots - maxVisible) then
        local btnW = 50
        local bx = px + pw - btnW - 8
        UI.setFont(gc, UI.F.TINY_B)
        setColor(gc, C.MENU_BORDER)
        gc:fillRect(bx, py + ph - 34, btnW, 14)
        setColor(gc, C.BG)
        local tw = gc:getStringWidth("Pg Dn")
        gc:drawString("Pg Dn", bx + (btnW - tw) / 2, py + ph - 33, "top")
    end
end

local function drawExplosion(gc, g)
    if not g.explosionActive then return end
    local progress = g.explosionTimer / 0.5
    if progress >= 1 then return end

    local sx, sy = gameToScreen(g.explosionX, g.explosionY)
    local maxR = 30
    local r = progress * maxR

    local col = lerpColor(C.BLACK, C.BG, progress)
    setColor(gc, col)
    gc:setPen("medium", "smooth")
    gc:drawArc(sx - r, sy - r, r * 2, r * 2, 0, 360)

    if progress < 0.6 then
        local innerR = r * 0.3
        setColor(gc, C.BLACK)
        gc:fillArc(sx - innerR, sy - innerR, innerR * 2, innerR * 2, 0, 360)
    end
end

local function drawParticles(gc, g)
    if #g.particles == 0 then return end
    for _, p in ipairs(g.particles) do
        if p.life > 0 then
            local alpha = p.life / p.maxLife
            local sx, sy = gameToScreen(p.x, p.y)
            local r = 1.5 + alpha * 1.5
            setColor(gc, lerpColor(C.BG, C.PARTICLE, alpha))
            gc:fillRect(sx - r, sy - r, r * 2, r * 2)
        end
    end
end

local function drawFlash(gc, g)
    if not g.flashActive then return end
    local progress = g.flashTimer / 0.3
    if progress >= 1 then return end
    setColor(gc, lerpColor(C.BLACK, C.BG, progress))
    gc:setPen("medium", "smooth")
    gc:drawRect(2, GRAPH_TOP + 2, SW - 4, GRAPH_H - 4)
end

local function drawMessage(gc, g)
    if not g.message or g.messageTimer <= 0 then return end
    local alpha = g.messageTimer > 0.6 and 1 or g.messageTimer / 0.6
    local col = lerpColor(C.BG, C.MSG, alpha)
    setColor(gc, col)
    UI.setFont(gc, {"sansserif", "b", 16})
    local sx, sy = gameToScreen(g.messageX or 0, g.messageY or 0)
    local mw = gc:getStringWidth(g.message)
    sx = clamp(sx, mw/2 + 4, SW - mw/2 - 4)
    sy = clamp(sy, GRAPH_TOP + 16, GRAPH_BOT - 16)
    gc:drawString(g.message, sx - mw/2, sy)
    UI.setFont(gc, UI.F.BODY)
end

local function drawGameOver(gc, g)
    if g.phase ~= "gameover" then return end

    local pw, ph = 230, 130
    local px = SW/2 - pw/2
    local py = GRAPH_TOP + GRAPH_H/2 - ph/2 - 5

    UI.drawPanel(gc, px, py, pw, ph, C.BG, C.MENU_BORDER)

    local cy = py + 30

    setColor(gc, C.BLACK)
    UI.setFont(gc, UI.F.TITLE)
    UI.drawCentered(gc, "GAME OVER", px, cy - 15, pw, "top")

    -- determine winner
    local winPlayer = 1
    if countAlive(g.players[2]) > countAlive(g.players[1]) then
        winPlayer = 2
    elseif countAlive(g.players[1]) == 0 and countAlive(g.players[2]) == 0 then
        winPlayer = nil
    end

    UI.setFont(gc, {"sansserif", "r", 13})
    local winText
    if winPlayer then
        local ptype = g.players[winPlayer].type == "ai" and "AI" or "Player " .. winPlayer
        winText = ptype .. " wins!"
    else
        winText = "Draw!"
    end
    setColor(gc, getPlayerColor(winPlayer or 1))
    UI.drawCentered(gc, winText, px, cy + 28, pw, "top")

    -- scores
    UI.setFont(gc, UI.F.BODY)
    setColor(gc, C.BLACK)
    local scoreStr = "Red: " .. countAlive(g.players[1]) .. "  |  Blue: " .. countAlive(g.players[2])
    UI.drawCentered(gc, scoreStr, px, cy + 48, pw, "top")

    -- buttons
    local btnY = py + ph - 30
    local btns = {
        {label="Play Again", x=px + 20, w=80},
        {label="Main Menu",  x=px + 130, w=80},
    }
    for i, btn in ipairs(btns) do
        UI.drawButton(gc, btn.x, btnY, btn.w, 22, btn.label, i == g.gameoverIdx, {
            font = UI.F.BODY,
            selFont = UI.F.BODY_B,
        })
    end
end

-- ============================================================
--  13.  MAIN  RENDER  FUNCTION
-- ============================================================

local function drawGame(gc, g)
    drawGrid(gc)
    drawAxes(gc)
    drawObstacles(gc, g)

    -- draw dead soldiers
    for _, player in ipairs(g.players) do
        for _, sol in ipairs(player.soldiers) do
            if not sol.alive then
                drawDeadSoldier(gc, sol)
            end
        end
    end

    -- draw alive soldiers
    for pi, player in ipairs(g.players) do
        for _, sol in ipairs(player.soldiers) do
            if sol.alive then
                local isActive = (pi == g.turn and g.gamePhase == "input" and
                    sol == getActiveSoldier(g))
                drawSoldier(gc, pi, sol, isActive)
            end
        end
    end

    drawDottedPreview(gc, g)
    drawTrajectory(gc, g)
    drawExplosion(gc, g)
    drawParticles(gc, g)
    drawMessage(gc, g)
    drawFlash(gc, g)
    drawHUDInfo(gc, g)
    drawInputBar(gc, g)
    drawGameOver(gc, g)
    drawTemplateMenu(gc, g)
    drawHistoryMenu(gc, g)
    drawDetailsPanel(gc, g)
end

-- ============================================================
--  14.  GAME  LOGIC  /  UPDATE
-- ============================================================

local function spawnExplosion(g, x, y)
    g.explosionX = x
    g.explosionY = y
    g.explosionActive = true
    g.explosionTimer = 0
end

local function spawnParticles(g, x, y, count)
    for i = 1, (count or 8) do
        local angle = math.random() * math.pi * 2
        local speed = 0.5 + math.random() * 2.5
        local vx = math.cos(angle) * speed
        local vy = math.sin(angle) * speed
        g.particles[#g.particles + 1] = {
            x = x, y = y, vx = vx, vy = vy,
            life = 0.4 + math.random() * 0.4,
            maxLife = 0.8,
        }
    end
end

local function showMessage(g, msg, x, y)
    g.message = msg
    g.messageX = x or 0
    g.messageY = y or 0
    g.messageTimer = 2.0
end

local function addHistory(g, funcStr)
    g.history[#g.history + 1] = funcStr
    if #g.history > 20 then
        table.remove(g.history, 1)
    end
end

local function addShotHistory(g, funcStr, playerIdx, turn, traj)
    local angle = 0
    if traj and #traj >= 2 then
        local dx = traj[2][1] - traj[1][1]
        local dy = traj[2][2] - traj[1][2]
        angle = math.atan2(dy, dx) * 180 / math.pi
    end
    g.shotHistory[#g.shotHistory + 1] = {
        func = funcStr,
        player = playerIdx,
        turn = turn,
        angle = angle,
        result = "fired",
    }
    if #g.shotHistory > 50 then
        table.remove(g.shotHistory, 1)
    end
end

local function doFire(g)
    if g.gamePhase ~= "input" then return end
    local player = g.players[g.turn]
    if player.type == "ai" then return end

    local rpn = parse(g.inputBuf.text)
    if not rpn then
        g.inputBuf.error = "parse error"
        return
    end

    local sol = getActiveSoldier(g)
    if not sol then return end

    local traj = computeTrajectory(rpn, sol.x, sol.y)
    if not traj then
        g.inputBuf.error = "invalid function"
        return
    end

    addHistory(g, g.inputBuf.text)
    addShotHistory(g, g.inputBuf.text, g.turn, g.turn, traj)
    g.firingEquation = g.inputBuf.text
    g.trajectory = traj
    g.trajectoryLen = #traj
    g.animIdx = 0
    g.gamePhase = "animating"
    g.inputBuf.error = nil
    g.previewRPN = nil
    g.previewTraj = nil
    g.timerPaused = true
    g.firingPlayerIdx = g.turn
    g.firingSoldier = sol
end

local function aiFire(g)
    if g.gamePhase ~= "input" then return end
    local player = g.players[g.turn]
    if player.type ~= "ai" then return end

    local funcStr = g.aiChosenFunc
    local sol = g.aiChosenSoldier
    if not funcStr or not sol then return end

    local rpn = parse(funcStr)
    if not rpn then
        g.aiChosenFunc = nil
        g.aiChosenSoldier = nil
        return
    end

    local traj = computeTrajectory(rpn, sol.x, sol.y)
    if not traj then
        g.aiChosenFunc = nil
        g.aiChosenSoldier = nil
        return
    end

    addShotHistory(g, funcStr, g.turn, g.turn, traj)
    g.firingEquation = funcStr
    g.trajectory = traj
    g.trajectoryLen = #traj
    g.animIdx = 0
    g.gamePhase = "animating"
    g.inputBuf.error = nil
    g.timerPaused = true
    g.aiChosenFunc = nil
    g.aiChosenSoldier = nil
    g.firingPlayerIdx = g.turn
    g.firingSoldier = sol
end

local function updateAnimating(g, dt)
    if not g.trajectory or g.animIdx >= g.trajectoryLen then
        -- animation finished
        g.gamePhase = "resolve"
        g.resolveTimer = 0
        g.timerPaused = false
        return
    end

    -- advance animation
    local steps = ANIM_STEPS_PER_FRAME
    for i = 1, steps do
        if g.animIdx >= g.trajectoryLen then break end
        g.animIdx = g.animIdx + 1
    end

    -- check collisions during animation
    if g.animIdx >= 2 and not g.obstacleHit then
        local trajSlice = {}
        for i = 1, g.animIdx do
            trajSlice[i] = g.trajectory[i]
        end

        -- check obstacle collision first
        local obsIdx, hitObs = checkObstacleCollisions(trajSlice, g.obstacles)
        if obsIdx then
            local pt = g.trajectory[obsIdx]
            spawnExplosion(g, pt[1], pt[2])
            spawnParticles(g, pt[1], pt[2], 15)
            showMessage(g, "OBSTACLE!", pt[1], pt[2])
            table.insert(hitObs.holes, {x=pt[1], y=pt[2], r=SOLDIER_RADIUS * 1.5})
            -- truncate the trajectory so the line stops at the obstacle
            g.trajectoryLen = obsIdx
            g.animIdx = obsIdx
            g.obstacleHit = true
            g.hitResult = {type="obstacle", x=pt[1], y=pt[2]}
            if #g.shotHistory > 0 then
                g.shotHistory[#g.shotHistory].result = "obstacle"
            end
            return
        end

        -- check soldier collisions (multiple hits allowed, skip the firing soldier)
        while true do
            local hitIdx, hitTarget = checkAllSoldierCollisions(
                trajSlice, g.players, g.firingPlayerIdx, g.firingSoldier)
            if not hitIdx then break end

            local pt = g.trajectory[hitIdx]
            spawnExplosion(g, pt[1], pt[2])
            spawnParticles(g, pt[1], pt[2], 12)

            -- kill the hit soldier
            g.players[hitTarget.playerIdx].soldiers[hitTarget.soldierIdx].alive = false

            local label
            if hitTarget.playerIdx == g.turn then
                label = "TEAM KILL!"
            else
                label = "HIT!"
            end
            showMessage(g, label, hitTarget.x, hitTarget.y)
            g.anySoldierHit = true
            g.hitResult = {type="soldier", playerIdx=hitTarget.playerIdx, soldierIdx=hitTarget.soldierIdx}
            if #g.shotHistory > 0 then
                g.shotHistory[#g.shotHistory].result = (hitTarget.playerIdx == g.turn) and "team kill" or "hit"
            end

            -- check win condition
            if countAlive(g.players[1]) == 0 or countAlive(g.players[2]) == 0 then
                g.gameoverPending = true
            end
        end
    end
end

local function updateResolve(g, dt)
    g.resolveTimer = g.resolveTimer + dt
    if g.resolveTimer > 1.0 then
        g.resolveTimer = 0
        if not g.anySoldierHit and not g.obstacleHit and #g.shotHistory > 0 then
            g.shotHistory[#g.shotHistory].result = "miss"
        end
        if g.gameoverPending then
            g.phase = "gameover"
            g.gamePhase = "gameover"
            return
        end
        Game.nextTurn(g)
        g.obstacleHit = nil
        g.anySoldierHit = false
    end
end

local function updatePreview(g)
    if g.gamePhase ~= "input" then return end
    if g.players[g.turn].type == "ai" then return end
    if not g.inputBuf.dirty then return end

    g.inputBuf.dirty = false
    g.previewTimer = 0
    g.previewRPN = nil
    g.previewTraj = nil

    if g.inputBuf.text == "" then return end

    local rpn = parse(g.inputBuf.text)
    if not rpn then return end
    g.previewRPN = rpn

    local sol = getActiveSoldier(g)
    if not sol then return end

    local traj = computeTrajectory(rpn, sol.x, sol.y)
    if traj then
        g.previewTraj = traj
    end
end

local function updateTimer(g, dt)
    if g.turnTimeSetting == 0 then return end  -- unlimited
    if g.timerPaused then return end
    if g.phase ~= "playing" then return end

    g.turnTimeLeft = g.turnTimeLeft - dt
    if g.turnTimeLeft <= 0 then
        g.turnTimeLeft = 0
        local sol = getActiveSoldier(g)
        if sol then
            showMessage(g, "TIME'S UP!", sol.x, sol.y)
        end
        Game.nextTurn(g)
        g.obstacleHit = nil
        g.anySoldierHit = false
    end
end

local function updateGame(g, dt)
    -- update timer
    updateTimer(g, dt)

    -- update preview
    if g.inputBuf.dirty then
        updatePreview(g)
    end

    -- update preview debounce timer
    if g.previewTimer < PREVIEW_DEBOUNCE then
        g.previewTimer = g.previewTimer + dt
    end

    -- AI thinking
    if g.gamePhase == "input" and g.players[g.turn].type == "ai" then
        g.aiThinkTimer = g.aiThinkTimer + dt
        if g.aiThinkTimer > 0.8 and not g.aiChosenFunc then
            aiChooseFunction(g)
            aiFire(g)
        end
    end

    -- animation
    if g.gamePhase == "animating" then
        updateAnimating(g, dt)
    end

    -- resolve
    if g.gamePhase == "resolve" then
        updateResolve(g, dt)
    end

    -- explosion
    if g.explosionActive then
        g.explosionTimer = g.explosionTimer + dt
        if g.explosionTimer >= 0.5 then
            g.explosionActive = false
        end
    end

    -- flash
    if g.flashActive then
        g.flashTimer = g.flashTimer + dt
        if g.flashTimer >= 0.3 then
            g.flashActive = false
        end
    end

    -- message
    if g.message and g.messageTimer > 0 then
        g.messageTimer = g.messageTimer - dt
        if g.messageTimer <= 0 then
            g.message = nil
        end
    end

    -- particles
    for i = #g.particles, 1, -1 do
        local p = g.particles[i]
        p.life = p.life - dt
        if p.life <= 0 then
            table.remove(g.particles, i)
        else
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            p.vx = p.vx * 0.95
            p.vy = p.vy * 0.95
        end
    end
end

-- ============================================================
--  15.  INPUT  HANDLING
-- ============================================================

local function handleGameCharIn(g, ch)
    if g.gamePhase ~= "input" then
        if g.showDetails and ch == "d" then
            g.showDetails = false
        end
        return
    end
    if g.players[g.turn].type == "ai" then return end

    if ch == "h" then
        menu.state = "help"
        menu.savedGame = g
        return
    end

    if ch == "d" then
        g.showDetails = not g.showDetails
        return
    end

    if ch:match("[%d%.%+%-%*%/%^%(%)xXyY%a]") then
        g.inputBuf:insert(ch:lower())
    end
end

local function handleGameBackspace(g)
    if g.gamePhase ~= "input" then return end
    if g.players[g.turn].type == "ai" then return end
    g.inputBuf:backspace()
end

local function handleGameDelete(g)
    if g.gamePhase ~= "input" then return end
    if g.players[g.turn].type == "ai" then return end
    g.inputBuf:deleteForward()
end

local function handleGameEnter(g)
    if g.showDetails then
        g.showDetails = false
        return
    end
    if g.showHistory then
        if g.historyIdx >= 1 and g.historyIdx <= #g.history then
            g.inputBuf:set(g.history[g.historyIdx])
        end
        g.showHistory = false
        return
    end
    if g.showTemplateMenu then
        if g.templateMenuIdx >= 1 and g.templateMenuIdx <= #TEMPLATES then
            g.inputBuf:insert(TEMPLATES[g.templateMenuIdx].insert)
        end
        g.showTemplateMenu = false
        return
    end
    if g.gamePhase == "gameover" then
        if g.gameoverIdx == 1 then
            -- "Play Again" — restart with same settings
            game = Game.create(buildSettingsFromGame(g))
        else
            -- "Main Menu"
            menu.state = "mainMenu"
            game = nil
        end
        return
    end
    if g.gamePhase == "input" then
        if g.players[g.turn].type == "human" then
            doFire(g)
        end
    end
end

local function handleGameEscape(g)
    if g.showDetails then
        g.showDetails = false
        return
    end
    if g.showTemplateMenu then
        g.showTemplateMenu = false
        return
    end
    if g.showHistory then
        g.showHistory = false
        return
    end
    if g.gamePhase == "input" or g.gamePhase == "gameover" then
        menu.state = "mainMenu"
        game = nil
    end
end

local function handleGameTab(g)
    if g.gamePhase == "input" then
        g.showTemplateMenu = not g.showTemplateMenu
    end
end

local function handleGameArrow(g, key)
    if g.showDetails then
        local maxVisible = 12
        local maxScroll = math.max(0, #g.shotHistory - maxVisible)
        if key == "down" then
            g.detailsScroll = math.min(g.detailsScroll + maxVisible, maxScroll)
        elseif key == "up" then
            g.detailsScroll = math.max(g.detailsScroll - maxVisible, 0)
        end
        return
    end
    if g.showTemplateMenu then
        local cols = 4
        local rows = math.ceil(#TEMPLATES / cols)
        local row = math.floor((g.templateMenuIdx - 1) / cols)
        local col = (g.templateMenuIdx - 1) % cols

        if key == "up" then
            row = row - 1
            if row < 0 then row = rows - 1 end
        elseif key == "down" then
            row = row + 1
            if row >= rows then row = 0 end
        elseif key == "left" then
            col = col - 1
            if col < 0 then col = cols - 1 end
        elseif key == "right" then
            col = col + 1
            if col >= cols then col = 0 end
        end

        g.templateMenuIdx = row * cols + col + 1
        if g.templateMenuIdx > #TEMPLATES then g.templateMenuIdx = #TEMPLATES end
        if g.templateMenuIdx < 1 then g.templateMenuIdx = 1 end
        return
    end

    if g.showHistory then
        if key == "up" then
            g.historyIdx = g.historyIdx - 1
            if g.historyIdx < 1 then g.historyIdx = #g.history end
        elseif key == "down" then
            g.historyIdx = g.historyIdx + 1
            if g.historyIdx > #g.history then g.historyIdx = 1 end
        end
        return
    end

    if g.gamePhase == "gameover" then
        if key == "left" or key == "right" then
            g.gameoverIdx = g.gameoverIdx == 1 and 2 or 1
        end
        return
    end

    if g.gamePhase == "input" then
        if key == "left" then
            g.inputBuf:moveLeft()
        elseif key == "right" then
            g.inputBuf:moveRight()
        elseif key == "up" or key == "down" then
            g.showHistory = true
            g.historyIdx = (key == "up") and 1 or #g.history
        end
    end
end

-- ============================================================
--  16.  MAIN  MENU  STATE  MACHINE
--      Flow:  mainMenu → modeMenu → settings → playing
-- ============================================================

local Menu = {}

function Menu.create()
    return {
        state = "mainMenu",     -- "mainMenu", "modeMenu", "settings", "playing"
        menuIdx = 1,
        settingsIdx = 1,
        gameMode = "pvp",
        soldiersPerPlayer = 2,
        obstacleDifficulty = "medium",
        turnTimeSetting = 60,
    }
end

local function handleMainMenuEnter(menu)
    local action = MENU_MAIN_ITEMS[menu.menuIdx].action
    if action == "modeMenu" then
        menu.state = "modeMenu"
        menu.menuIdx = 1
    elseif action == "help" then
        menu.state = "help"
    elseif action == "quit" then
        return "quit"
    end
    return nil
end

local function handleModeMenuEnter(menu)
    menu.gameMode = MENU_MODE_ITEMS[menu.menuIdx].mode
    menu.state = "settings"
    menu.settingsIdx = 1
    return nil
end

local function handleSettingsEnter(menu)
    local nSettings = #MENU_SETTINGS_ITEMS
    local nButtons = #MENU_SETTINGS_BUTTONS
    if menu.settingsIdx == nSettings + 1 then
        menu.state = "playing"
        return "start"
    elseif menu.settingsIdx == nSettings + 2 then
        menu.state = "modeMenu"
        menu.menuIdx = 1
        menu.settingsIdx = 1
    end
    return nil
end

local function handleSettingsArrow(menu, key)
    local nSettings = #MENU_SETTINGS_ITEMS
    local nItems = nSettings + #MENU_SETTINGS_BUTTONS

    if key == "up" then
        menu.settingsIdx = menu.settingsIdx - 1
        if menu.settingsIdx < 1 then menu.settingsIdx = nItems end
    elseif key == "down" then
        menu.settingsIdx = menu.settingsIdx + 1
        if menu.settingsIdx > nItems then menu.settingsIdx = 1 end
    elseif (key == "left" or key == "right") and menu.settingsIdx <= nSettings then
        local s = MENU_SETTINGS_ITEMS[menu.settingsIdx]
        local dir = (key == "left") and -1 or 1
        menu[s.key] = cycleValue(menu[s.key], s.values, dir)
    end
    return nil
end

local function handleMenuArrow(menu, key)
    if menu.state == "mainMenu" then
        local n = #MENU_MAIN_ITEMS
        if key == "up" then
            menu.menuIdx = menu.menuIdx - 1
            if menu.menuIdx < 1 then menu.menuIdx = n end
        elseif key == "down" then
            menu.menuIdx = menu.menuIdx + 1
            if menu.menuIdx > n then menu.menuIdx = 1 end
        end
    elseif menu.state == "modeMenu" then
        local n = #MENU_MODE_ITEMS
        if key == "up" then
            menu.menuIdx = menu.menuIdx - 1
            if menu.menuIdx < 1 then menu.menuIdx = n end
        elseif key == "down" then
            menu.menuIdx = menu.menuIdx + 1
            if menu.menuIdx > n then menu.menuIdx = 1 end
        end
    elseif menu.state == "settings" then
        handleSettingsArrow(menu, key)
    end
end

local function handleMenuEnter(menu)
    if menu.state == "mainMenu" then
        return handleMainMenuEnter(menu)
    elseif menu.state == "modeMenu" then
        return handleModeMenuEnter(menu)
    elseif menu.state == "settings" then
        return handleSettingsEnter(menu)
    end
    return nil
end

local function handleMenuEscape(menu)
    if menu.state == "modeMenu" then
        menu.state = "mainMenu"
        menu.menuIdx = 1
    elseif menu.state == "settings" then
        menu.state = "modeMenu"
        menu.menuIdx = 1
        menu.settingsIdx = 1
    elseif menu.state == "mainMenu" then
        return "quit"
    end
    return nil
end

local function handleMenuTab(menu)
    -- no-op in menu
end

local function handleMenuCharIn(menu, ch)
    -- no-op in menu
end

-- ============================================================
--  17.  EVENT  HANDLERS  (TI-NSPIRE  API)
-- ============================================================

function on.construction()
    menu = Menu.create()
    timer.start(TIMER_PERIOD)
end

function on.paint(gc)
    if not menu then return end

    if menu.state == "help" then
        drawHelpPage(gc)
    elseif menu.state == "playing" and game then
        drawGame(gc, game)
    elseif menu.state == "settings" then
        drawSettingsMenu(gc, menu)
    elseif menu.state == "modeMenu" then
        drawModeMenu(gc, menu)
    else
        drawMainMenu(gc, menu)
    end
end

function on.timer()
    if menu.state == "playing" and game then
        updateGame(game, TIMER_PERIOD)
    end
    platform.window:invalidate()
end

function on.charIn(ch)
    if menu.state == "playing" and game then
        handleGameCharIn(game, ch)
    elseif menu.state == "settings" then
        -- no char input in settings
    elseif menu.state == "mainMenu" then
        -- no char input in main menu
    elseif menu.state == "help" then
        -- any key returns to main menu or game
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    end
end

function on.backspaceKey()
    if menu.state == "help" then
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    elseif menu.state == "playing" and game then
        handleGameBackspace(game)
    end
end

function on.enterKey()
    if menu.state == "help" then
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    elseif menu.state == "playing" and game then
        handleGameEnter(game)
    else
        local result = handleMenuEnter(menu)
        if result == "start" then
            game = Game.create(buildSettingsFromMenu(menu))
        elseif result == "quit" then
            -- return to calculator
            timer.stop()
            platform.window:invalidate()
        end
    end
end

function on.escapeKey()
    if menu.state == "help" then
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    elseif menu.state == "playing" and game then
        handleGameEscape(game)
    else
        local result = handleMenuEscape(menu)
        if result == "quit" then
            timer.stop()
            platform.window:invalidate()
        end
    end
end

function on.tabKey()
    if menu.state == "help" then
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    elseif menu.state == "playing" and game then
        handleGameTab(game)
    end
end

function on.arrowKey(key)
    if menu.state == "help" then
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    elseif menu.state == "playing" and game then
        handleGameArrow(game, key)
    else
        handleMenuArrow(menu, key)
    end
end

function on.deleteKey()
    if menu.state == "help" then
        if menu.savedGame then
            game = menu.savedGame
            menu.savedGame = nil
            menu.state = "playing"
        else
            menu.state = "mainMenu"
        end
    elseif menu.state == "playing" and game then
        handleGameDelete(game)
    end
end
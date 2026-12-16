-- Shared drawing helpers: palette, fonts, buttons, bars and cards.
local registry = require("src.core.registry")
local cards = require("src.game.cards")
local screen = require("src.core.screen")
local util = require("src.core.util")
local sprites = require("src.ui.sprites")

local ui = {}
local lg = love.graphics

local function hex(h)
  return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255 }
end

-- Pastel pink / purple theme. Each suit's floors tint the trim and felt
-- (see ui.set_suit); everything else stays the House's pink and purple.
ui.colors = {
  bg = hex("#1e1726"), panel = hex("#2c2238"), panel_hi = hex("#3b2e4c"),
  text = hex("#f3e8f7"), dim = hex("#a796b5"), accent = hex("#e46ab3"),
  accent2 = hex("#b48ee8"), good = hex("#8fdca4"), bad = hex("#ef7d8f"),
  gold = hex("#f2cf7a"), card = hex("#fbf4ee"), red_suit = hex("#d9486b"),
  black_suit = hex("#3a2f4a"), floor = hex("#2a2133"), floor2 = hex("#2f2539"),
  outline = hex("#120c18"),
}

ui.suit_themes = {
  spades   = { trim = hex("#d9cfdc"), trim_dim = hex("#7d6a92"), felt = hex("#211a2b"), felt2 = hex("#2a2236"), glow = hex("#ff78be") },
  hearts   = { trim = hex("#f5b8cf"), trim_dim = hex("#9a5a7a"), felt = hex("#2a1824"), felt2 = hex("#35202e"), glow = hex("#ff5d8f") },
  clubs    = { trim = hex("#9ff0e0"), trim_dim = hex("#4f7f8a"), felt = hex("#171d2b"), felt2 = hex("#1e2638"), glow = hex("#6cf2ff") },
  diamonds = { trim = hex("#f2cf7a"), trim_dim = hex("#8a6d3a"), felt = hex("#231c22"), felt2 = hex("#2e252a"), glow = hex("#ffd36b") },
}

-- Switches the per-suit look (trim, felt, glow colours and corner pips).
function ui.set_suit(suit)
  local th = ui.suit_themes[suit] or ui.suit_themes.spades
  ui.suit_name = ui.suit_themes[suit] and suit or "spades"
  for k, v in pairs(th) do ui.colors[k] = v end
end
ui.set_suit("spades")

-- Fonts: Jersey 10 for text, Jacquard 12 (blackletter pixel) for names
-- and titles, both under the SIL Open Font License (assets/fonts).
local FONT_BODY, FONT_TITLE = "assets/fonts/Jersey10-Regular.ttf", "assets/fonts/Jacquard12-Regular.ttf"
ui.font_defs = {
  small = { FONT_BODY, 9 }, body = { FONT_BODY, 11 }, med = { FONT_BODY, 13 },
  num = { FONT_BODY, 20 }, name = { FONT_TITLE, 12 }, big = { FONT_TITLE, 18 }, huge = { FONT_TITLE, 30 },
}

-- Fonts are rasterised at the real screen size so text stays sharp at any
-- scale; ui.text draws them back down into grid units.
function ui.make_fonts(scale)
  ui.font_scale = scale
  ui.fonts = {}
  for name, def in pairs(ui.font_defs) do
    local px = math.max(6, math.floor(def[2] * scale + 0.5))
    local ok, f = pcall(lg.newFont, def[1], px)
    if not ok then f = lg.newFont(px) end
    ui.fonts[name] = f
  end
end

function ui.load()
  ui.make_fonts(screen.scale)
  table.insert(screen.on_resize, ui.make_fonts)
  ui.card_w, ui.card_h = 48, 66
end

function ui.font_h(name) return ui.fonts[name or "body"]:getHeight() / ui.font_scale end
function ui.font_w(name, str) return ui.fonts[name or "body"]:getWidth(str) / ui.font_scale end

function ui.color(c, a)
  if type(c) == "string" then c = ui.colors[c] end
  lg.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

function ui.text(str, x, y, font, color, align, width)
  local f = ui.fonts[font or "body"]
  local k = ui.font_scale
  lg.setFont(f)
  lg.push()
  lg.translate(x, y)
  lg.scale(1 / k)
  -- One-pixel drop shadow so text reads on any background.
  local sh = math.max(1, math.floor(k + 0.5))
  ui.color("outline", 0.85)
  if align then lg.printf(str, 0, sh, (width or 0) * k, align) else lg.print(str, 0, sh) end
  ui.color(color or "text")
  if align then
    lg.printf(str, 0, 0, (width or 0) * k, align)
  else
    lg.print(str, 0, 0)
  end
  lg.pop()
end

-- Text vertically centred in a box.
function ui.text_mid(str, x, y, w, h, font, color, align)
  local fh = ui.font_h(font)
  ui.text(str, x, y + (h - fh) / 2, font, color, align or "center", w)
end

local function frame(x, y, w, h, c, a)
  ui.color(c, a)
  lg.rectangle("fill", x, y, w, 1)
  lg.rectangle("fill", x, y + h - 1, w, 1)
  lg.rectangle("fill", x, y + 1, 1, h - 2)
  lg.rectangle("fill", x + w - 1, y + 1, 1, h - 2)
end
ui.frame = frame

-- Themed panel: dark outline, felt fill, inner trim line and a suit pip in
-- each corner (like the corners of a playing card). `style` is a colour name
-- for the fill, or a table { fill =, trim =, pips = false }.
function ui.panel(x, y, w, h, style, radius)
  x, y, w, h = math.floor(x + 0.5), math.floor(y + 0.5), math.floor(w + 0.5), math.floor(h + 0.5)
  local opts = type(style) == "table" and style or { fill = style }
  local fill = opts.fill or "panel"
  -- Small bars and chips (radius 1) are just filled boxes.
  if radius == 1 or h < 8 or w < 8 then
    ui.color(fill)
    lg.rectangle("fill", x, y, w, h)
    return
  end
  ui.color("outline")
  lg.rectangle("fill", x - 1, y, w + 2, h)
  lg.rectangle("fill", x, y - 1, w, h + 2)
  ui.color(fill)
  lg.rectangle("fill", x, y, w, h)
  -- Top highlight, bottom shade.
  ui.color({ 1, 1, 1 }, 0.05)
  lg.rectangle("fill", x, y, w, 1)
  ui.color({ 0, 0, 0 }, 0.18)
  lg.rectangle("fill", x, y + h - 2, w, 2)
  if w >= 24 and h >= 18 then
    frame(x + 2, y + 2, w - 4, h - 4, opts.trim or "trim_dim", opts.trim_alpha or 0.75)
    if opts.pips ~= false and w >= 40 and h >= 28 then
      local si = ({ spades = 1, hearts = 2, clubs = 3, diamonds = 4 })[ui.suit_name] or 1
      ui.color(opts.trim or "trim_dim")
      sprites.draw("assets/sprites/cards/suits_small.png", si, x + 4, y + 4)
      sprites.draw("assets/sprites/cards/suits_small.png", si, x + w - 9, y + h - 9)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

-- Draws a button and returns true when the mouse is over it.
function ui.button(label, x, y, w, h, enabled)
  local mx, my = screen.mouse()
  local hover = enabled ~= false and util.point_in_rect(mx, my, x, y, w, h)
  local style
  if enabled == false then style = { fill = "panel", trim = "outline", pips = false }
  elseif hover then style = { fill = "accent", trim = "text", trim_alpha = 0.9, pips = false }
  else style = { fill = "panel_hi", trim = "trim", trim_alpha = 0.55, pips = false } end
  ui.panel(x, y, w, h, style)
  ui.text_mid(label, x, y - 1, w, h, "med", enabled == false and "dim" or "text")
  return hover
end

-- Bars get a dark frame and a lighter top edge, like a tube of liquid.
function ui.bar(x, y, w, h, value, max, color, label)
  x, y, w, h = math.floor(x + 0.5), math.floor(y + 0.5), math.floor(w + 0.5), math.floor(h + 0.5)
  ui.color("outline")
  lg.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
  ui.color("panel")
  lg.rectangle("fill", x, y, w, h)
  if max > 0 and value > 0 then
    local fw = math.max(1, math.floor(w * math.min(value, max) / max))
    ui.color(color)
    lg.rectangle("fill", x, y, fw, h)
    ui.color({ 1, 1, 1 }, 0.3)
    lg.rectangle("fill", x, y, fw, 1)
    ui.color({ 0, 0, 0 }, 0.2)
    lg.rectangle("fill", x, y + h - 1, fw, 1)
  end
  if label then ui.text_mid(label, x, y, w, h, "small", "text") end
end

-- The battle table: felt in the floor's colours, a faint pattern of suit
-- pips and a dark vignette at the edges.
function ui.felt(w, h, t)
  ui.color("felt")
  lg.rectangle("fill", 0, 0, w, h)
  local si = ({ spades = 1, hearts = 2, clubs = 3, diamonds = 4 })[ui.suit_name] or 1
  ui.color("felt2")
  local step = 24
  for gy = 0, math.ceil(h / step) do
    for gx = 0, math.ceil(w / step) do
      local ox = (gy % 2) * step / 2
      sprites.draw("assets/sprites/cards/suits_small.png", si, gx * step + ox - 2, gy * step - 2)
    end
  end
  for i = 0, 7 do
    ui.color("outline", 0.09)
    lg.rectangle("fill", 0, i * 3, w, 3)
    lg.rectangle("fill", 0, h - (i + 1) * 3, w, 3)
    lg.rectangle("fill", i * 3, 0, 3, h)
    lg.rectangle("fill", w - (i + 1) * 3, 0, 3, h)
  end
  lg.setColor(1, 1, 1, 1)
end

-- Suit symbols drawn with shapes (the default font has no suit glyphs).
function ui.suit(suit, cx, cy, s)
  if suit == "hearts" then
    lg.circle("fill", cx - s * 0.25, cy - s * 0.15, s * 0.28)
    lg.circle("fill", cx + s * 0.25, cy - s * 0.15, s * 0.28)
    lg.polygon("fill", cx - s * 0.52, cy - 0.05 * s, cx + s * 0.52, cy - 0.05 * s, cx, cy + s * 0.5)
  elseif suit == "diamonds" then
    lg.polygon("fill", cx, cy - s * 0.55, cx + s * 0.4, cy, cx, cy + s * 0.55, cx - s * 0.4, cy)
  elseif suit == "clubs" then
    lg.circle("fill", cx, cy - s * 0.25, s * 0.24)
    lg.circle("fill", cx - s * 0.26, cy + s * 0.08, s * 0.24)
    lg.circle("fill", cx + s * 0.26, cy + s * 0.08, s * 0.24)
    lg.polygon("fill", cx, cy, cx - s * 0.15, cy + s * 0.52, cx + s * 0.15, cy + s * 0.52)
  else -- spades
    lg.circle("fill", cx - s * 0.24, cy + s * 0.1, s * 0.26)
    lg.circle("fill", cx + s * 0.24, cy + s * 0.1, s * 0.26)
    lg.polygon("fill", cx - s * 0.49, cy + 0.06 * s, cx + s * 0.49, cy + 0.06 * s, cx, cy - s * 0.52)
    lg.polygon("fill", cx, cy + s * 0.1, cx - s * 0.15, cy + s * 0.55, cx + s * 0.15, cy + s * 0.55)
  end
end

ui.card_w, ui.card_h = 48, 66

function ui.edition_color(card)
  local ed = card.edition and registry.editions[card.edition]
  if not ed then return nil end
  if card.edition == "holographic" then
    local t = love.timer.getTime()
    return { 0.7 + 0.3 * math.sin(t * 3), 0.7 + 0.3 * math.sin(t * 3 + 2), 0.7 + 0.3 * math.sin(t * 3 + 4) }
  end
  return ed.color or ui.colors.accent2
end

local SUIT_INDEX = { spades = 1, hearts = 2, clubs = 3, diamonds = 4 }
local CARD = "assets/sprites/cards/"

-- Draws a pixel-art card with its top-left at x, y (grid units).
-- opts: selected, hover, dim.
function ui.card(card, x, y, opts)
  opts = opts or {}
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  local w, h = ui.card_w, ui.card_h
  local a = opts.dim and 0.45 or 1
  ui.color({ 0, 0, 0 }, 0.3 * a)
  lg.rectangle("fill", x + 2, y + 3, w, h, 3, 3)
  lg.setColor(1, 1, 1, a)
  sprites.draw(CARD .. "face.png", 1, x, y)
  local ec = ui.edition_color(card)
  if ec then
    ui.color(ec, 0.28 * a)
    lg.rectangle("fill", x + 5, y + 5, w - 10, h - 10)
    ui.color(ec, a)
    lg.rectangle("fill", x + 2, y + 2, w - 4, 2)
    lg.rectangle("fill", x + 2, y + h - 4, w - 4, 2)
    lg.rectangle("fill", x + 2, y + 2, 2, h - 4)
    lg.rectangle("fill", x + w - 4, y + 2, 2, h - 4)
  end
  local col = cards.is_red(card) and ui.colors.red_suit or ui.colors.black_suit
  local si = SUIT_INDEX[card.suit] or 1
  ui.color(col, a)
  sprites.draw(CARD .. "ranks.png", card.rank - 1, x + 5, y + 6, { scale = 2 })
  sprites.draw(CARD .. "suits_small.png", si, x + 6, y + 19)
  sprites.draw(CARD .. "suits_small.png", si, x + w - 11, y + h - 11)
  if card.rank >= 11 and card.rank <= 13 then
    sprites.draw(CARD .. "crown.png", 1, x + 17, y + 22, { scale = 2 })
  end
  sprites.draw(CARD .. "suits_big.png", si, x + 11, y + 33, { scale = 2 })
  if opts.selected or opts.hover then
    ui.color(opts.selected and "accent" or "accent2")
    lg.rectangle("fill", x - 2, y - 2, w + 4, 2)
    lg.rectangle("fill", x - 2, y + h, w + 4, 2)
    lg.rectangle("fill", x - 2, y, 2, h)
    lg.rectangle("fill", x + w, y, 2, h)
  end
  lg.setColor(1, 1, 1, 1)
end

-- Card back (for draw piles).
function ui.card_back(x, y)
  ui.color({ 0, 0, 0 }, 0.3)
  lg.rectangle("fill", math.floor(x) + 2, math.floor(y) + 3, ui.card_w, ui.card_h, 3, 3)
  lg.setColor(1, 1, 1, 1)
  sprites.draw(CARD .. "back.png", 1, x, y)
end

-- Enemy sprite (animated) with its feet at (cx, bottom); falls back to a
-- simple token if the enemy has no sprite. scale 1 in rooms, 2 in battle.
function ui.enemy(def, cx, bottom, scale, t, flash)
  scale = scale or 1
  if def.sprite and sprites.get(def.sprite) then
    local fw, fh = sprites.size(def.sprite)
    local frame = math.floor((t or 0) * 6) + 1
    sprites.draw_flash(def.sprite, frame, cx - fw * scale / 2, bottom - fh * scale, { scale = scale }, flash)
  else
    ui.enemy_token(def, cx, bottom - 12 * scale, 10 * scale, flash)
  end
  lg.setColor(1, 1, 1, 1)
end

-- Placeholder token for enemies without a sprite (e.g. from mods).
function ui.enemy_token(def, x, y, r, flash)
  x, y = math.floor(x), math.floor(y)
  if flash and flash > 0 then ui.color({ 1, 1, 1 }) else ui.color(def.color or ui.colors.accent) end
  lg.rectangle("fill", x - r * 0.75, y - r, r * 1.5, r * 2, 2, 2)
  ui.color("black_suit")
  lg.rectangle("line", x - r * 0.75 + 0.5, y - r + 0.5, r * 1.5 - 1, r * 2 - 1, 2, 2)
  ui.text_mid(def.glyph or "?", x - r, y - r, r * 2, r * 2, r > 14 and "big" or "med", "black_suit")
end

-- Tooltip box near the mouse.
function ui.tooltip(lines, x, y)
  local w = 0
  for _, l in ipairs(lines) do w = math.max(w, ui.font_w("body", l)) end
  w = w + 10
  local lh = ui.font_h("body")
  local h = #lines * lh + 6
  x = math.min(x, screen.w - w - 2)
  y = math.max(2, y - h)
  ui.panel(x, y, w, h, "panel_hi")
  for i, l in ipairs(lines) do ui.text(l, x + 5, y + 3 + (i - 1) * lh, "body", i == 1 and "accent" or "text") end
end

return ui

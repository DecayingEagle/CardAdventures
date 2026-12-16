-- Item icons and the row of items you hold (active, Omen cards, passives),
-- shared by the room and battle screens. Hovering an icon shows what it does.
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local sprites = require("src.ui.sprites")

local lg = love.graphics
local hud = {}

local ICONS = "assets/sprites/items/"
hud.PICKUP_ICON = { key = ICONS .. "key.png", heal = ICONS .. "wreath.png",
  card_pack = ICONS .. "card_pack.png", gold = ICONS .. "grave_goods.png" }

function hud.icon_path(p)
  if p.kind == "item" then return registry.items[p.id] and registry.items[p.id].sprite end
  return hud.PICKUP_ICON[p.kind]
end

-- Draws a 16x16 icon; falls back to a lettered tile if the sprite is missing.
function hud.icon(path, x, y, scale, label)
  lg.setColor(1, 1, 1, 1)
  if path and sprites.draw(path, 1, x, y, { scale = scale or 1 }) then return end
  local s = 16 * (scale or 1)
  ui.panel(x, y, s, s, "panel_hi", 2)
  ui.text_mid(label or "?", x, y, s, s, "small", "text")
end

local function slot_box(x, y, key, hot)
  ui.panel(x - 2, y - 2, 20, 20, hot and "panel_hi" or "panel", 2)
  if key then ui.text(key, x + 12, y + 10, "small", "dim") end
end

-- Draws the run's items in a grid starting at x, y with `cols` 18px columns.
-- Returns hover areas for hud.tooltip.
function hud.bar(run, x, y, cols)
  local areas, i = {}, 0
  local function next_cell()
    local cx, cy = x + (i % cols) * 22, y + math.floor(i / cols) * 22
    i = i + 1
    return cx, cy
  end
  -- Active item with charge pips.
  local cx, cy = next_cell()
  if run.active then
    local def = registry.items[run.active.id]
    local full = run.active.charge >= (def.charge or 1)
    slot_box(cx, cy, "Q", full)
    hud.icon(def.sprite, cx, cy, 1, def.name:sub(1, 1))
    local n = def.charge or 1
    local pw = math.max(1, math.floor((18 - (n - 1)) / n))
    for k = 1, n do
      ui.color(k <= run.active.charge and (full and "good" or "gold") or "outline")
      lg.rectangle("fill", cx - 1 + (k - 1) * (pw + 1), cy + 17, pw, 2)
    end
    table.insert(areas, { cx, cy, 16, 16, { kind = "item", id = run.active.id }, run.active })
  else
    slot_box(cx, cy, "Q")
  end
  -- Omen cards (2 pockets).
  for k = 1, 2 do
    cx, cy = next_cell()
    local id = run.consumables[k]
    slot_box(cx, cy, k == 1 and "E" or nil)
    if id then
      hud.icon(registry.items[id].sprite, cx, cy, 1, "O")
      table.insert(areas, { cx, cy, 16, 16, { kind = "item", id = id } })
    end
  end
  for _, id in ipairs(run.items) do
    cx, cy = next_cell()
    local def = registry.items[id]
    hud.icon(def and def.sprite, cx, cy, 1, def and def.name:sub(1, 1))
    table.insert(areas, { cx, cy, 16, 16, { kind = "item", id = id } })
  end
  return areas
end

-- Tooltip for whichever icon the mouse is over.
function hud.tooltip(areas)
  local items = require("src.game.items")
  local mx, my = screen.mouse()
  for _, a in ipairs(areas or {}) do
    if util.point_in_rect(mx, my, a[1], a[2], a[3], a[4]) then
      local lines = items.describe(a[5])
      if a[6] then
        local def = registry.items[a[6].id]
        lines[#lines] = ("Charge %d/%d (clear rooms to recharge)"):format(a[6].charge, def.charge or 1)
      end
      ui.tooltip(lines, a[1] + 20, a[2] + 40)
      return
    end
  end
end

return hud

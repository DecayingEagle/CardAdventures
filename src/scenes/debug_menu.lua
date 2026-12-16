-- F1 debug menu: jump to any room, start any fight, cheat resources,
-- reload mods. Everything here is for testing.
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local mods = require("src.core.mods")

local P = screen.px
local lg = love.graphics

local Menu = {}
Menu.__index = Menu

function Menu.new(game)
  local self = setmetatable({ game = game, sel = 1, scroll = 0 }, Menu)
  self:build()
  return self
end

function Menu:build()
  local g, run = self.game, self.game.run
  local items = {}
  local function add(label, fn, section) table.insert(items, { label = label, fn = fn, section = section }) end
  add("New floor 1 run", function() scenes.pop(); g.new_run() end, "Floor")
  add("Debug hub run", function() scenes.pop(); g.new_run(nil, "debug_hub") end, "Floor")
  if run.floor then
    add("Reveal the map", function()
      for id, r in pairs(run.floor.rooms) do run.floor.visited[id] = true; if r.cell.type == "secret" then run.floor.found[id] = true end end
    end, "Floor")
    add("+1 key", function() run.player.keys = run.player.keys + 1 end, "Floor")
    local order = { start = 1, treasure = 2, shop = 3, secret = 4, boss = 5 }
    local list = {}
    for id, r in pairs(run.floor.rooms) do table.insert(list, r) end
    table.sort(list, function(a, b2) return (order[a.cell.type] or 9) < (order[b2.cell.type] or 9) or
      (order[a.cell.type] or 9) == (order[b2.cell.type] or 9) and a.id < b2.id end)
    for _, r in ipairs(list) do
      add(("Go to %s room: %s"):format(r.cell.type, r.name), function() scenes.pop(); g.enter_room(r.id) end, "Floor")
    end
  end
  for _, room in ipairs(registry.list("rooms")) do
    if not room.meta.floor then
      add(("%s  (%s)"):format(room.name, room.id), function()
        scenes.pop(); g.enter_room(room.id)
      end, "Debug rooms")
    end
  end
  for _, it in ipairs(registry.list("items")) do
    add(("Give %s (%s)"):format(it.name, it.kind), function()
      local items_mod = require("src.game.items")
      local ok = items_mod.give(run, it.id)
      if ok and run.active and run.active.id == it.id then run.active.charge = it.charge or 1 end
    end, "Items")
  end
  for _, e in ipairs(registry.list("enemies")) do
    add(("Fight %s  (%d hp)"):format(e.name, e.hp), function()
      scenes.pop(); g.start_battle({ { id = e.id } }, {}, function(r) if r == "lost" then g.game_over() end end)
    end, "Battles")
  end
  add("Fight all enemies at once", function()
    local foes = {}
    for _, e in ipairs(registry.list("enemies")) do table.insert(foes, { id = e.id }) end
    scenes.pop(); g.start_battle(foes, {}, function(r) if r == "lost" then g.game_over() end end)
  end, "Battles")
  add("Heal to full", function() run.player.hp = run.player.max_hp end, "Cheats")
  add("+50 gold", function() run.player.gold = run.player.gold + 50 end, "Cheats")
  add("+20 max HP", function() run.player.max_hp = run.player.max_hp + 20; run.player.hp = run.player.hp + 20 end, "Cheats")
  for _, ed in ipairs(registry.list("editions")) do
    add("Add a random " .. ed.name .. " card", function()
      local c = run:random_card(); c.edition = ed.id; table.insert(run.deck, c)
    end, "Cheats")
  end
  add("Show reward screen", function() scenes.pop(); g.show_reward(10) end, "Cheats")
  add("Toggle hitboxes", function() g.debug.hitboxes = not g.debug.hitboxes end, "Tools")
  add("Reload mods and restart run (F5)", function() mods.load_all(); g.new_run() end, "Tools")
  add("New run", function() g.new_run() end, "Tools")
  self.items = items
end

local ROW = 13
local TOP = 46
local VISIBLE = 21

function Menu:item_at(mx, my)
  for i = 1, VISIBLE do
    local idx = i + self.scroll
    if self.items[idx] and util.point_in_rect(mx, my, P(130), P(TOP + (i - 1) * ROW), P(380), P(ROW)) then return idx end
  end
end

function Menu:activate(i)
  local it = self.items[i]
  if it then it.fn() end
end

function Menu:keep_visible()
  if self.sel <= self.scroll then self.scroll = self.sel - 1 end
  if self.sel > self.scroll + VISIBLE then self.scroll = self.sel - VISIBLE end
end

function Menu:action(name)
  if name == "cancel" or name == "debug_menu" then scenes.pop()
  elseif name == "up" or name == "throw_up" then self.sel = math.max(1, self.sel - 1); self:keep_visible()
  elseif name == "down" or name == "throw_down" then self.sel = math.min(#self.items, self.sel + 1); self:keep_visible()
  elseif name == "confirm" or name == "throw" then self:activate(self.sel) end
end

function Menu:wheelmoved(_, y)
  self.scroll = util.clamp(self.scroll - y, 0, math.max(0, #self.items - VISIBLE))
end

function Menu:mousepressed(x, y, button)
  if button ~= 1 then return end
  local i = self:item_at(screen.to_virtual(x, y))
  if i then self:activate(i) end
end

function Menu:draw()
  ui.color("bg", 0.8)
  lg.rectangle("fill", 0, 0, screen.w, screen.h)
  ui.panel(P(120), P(14), P(400), P(332), "panel", P(4))
  ui.text("Debug menu", P(130), P(18), "big", "accent")
  ui.text("Esc close   Arrows/WS + Enter, or click", P(130), P(36), "small", "dim")
  local mx, my = screen.mouse()
  local hover = self:item_at(mx, my)
  local last_section
  for i = 1, VISIBLE do
    local idx = i + self.scroll
    local it = self.items[idx]
    if not it then break end
    local y = P(TOP + (i - 1) * ROW)
    if idx == self.sel or idx == hover then ui.panel(P(128), y, P(384), P(ROW), "panel_hi", 2) end
    if it.section ~= last_section then
      ui.text(it.section, P(130), y + P(2), "small", "accent2")
      last_section = it.section
    end
    ui.text(it.label, P(176), y + P(1), "body", idx == self.sel and "accent" or "text")
  end
  if #mods.errors > 0 then
    ui.text("Mod errors: " .. mods.errors[1], P(130), P(330), "small", "bad", "left", P(380))
  end
end

return Menu

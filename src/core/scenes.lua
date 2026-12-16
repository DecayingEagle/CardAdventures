-- Minimal scene stack. A scene is a table with optional enter, leave,
-- update, draw, keypressed, mousepressed and wheelmoved functions.
-- Only the top scene gets input; scenes below it still draw (for overlays).
local scenes = { stack = {} }

function scenes.top() return scenes.stack[#scenes.stack] end

local function call(scene, fn, ...)
  if scene and scene[fn] then return scene[fn](scene, ...) end
end

-- Replace the whole stack with one scene.
function scenes.switch(scene, ...)
  while #scenes.stack > 0 do call(table.remove(scenes.stack), "leave") end
  table.insert(scenes.stack, scene)
  call(scene, "enter", ...)
end

function scenes.push(scene, ...)
  table.insert(scenes.stack, scene)
  call(scene, "enter", ...)
end

function scenes.pop(...)
  call(table.remove(scenes.stack), "leave")
  call(scenes.top(), "resume", ...)
end

function scenes.update(dt) call(scenes.top(), "update", dt) end

function scenes.draw()
  for _, s in ipairs(scenes.stack) do call(s, "draw") end
end

function scenes.dispatch(fn, ...) return call(scenes.top(), fn, ...) end

return scenes

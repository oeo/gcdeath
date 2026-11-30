-- lib/chat.luau
-- Sends one line through the game's chat box and makes sure of it at every
-- step: the box is opened and seen open, the line is typed, read back and
-- compared, and only then sent and the box seen closed. A key the player
-- presses while the box is open would land in the line, and a "/run" with a
-- stray character in front is no command but a message to everyone in the
-- channel, so a line that does not read back exactly is thrown away instead.

local grid = require("lib.grid")

local chat = {}

-- how long the game gets to open or close the box (it takes 16 to 72 ms)
local BOX_MS = 500
-- how long the player gets to let go of the key that started this
local RELEASE_MS = 1000
-- between typing and reading back, and for the copy to reach the clipboard
local SETTLE_MS = 80
local POLL_MS = 10

-- Leaving WoW pauses a line on its way. Typed on return it would land in a
-- game that has moved on, perhaps a different group, so it is dropped instead.
local left_wow = false
rb.on("blur", function()
  left_wow = true
end)

-- Waits until done() is true; false when it is still not after ms.
local function wait_until(done, ms)
  local waited = 0
  while not done() and waited < ms do
    rb.sleep(POLL_MS)
    waited += POLL_MS
  end
  return done()
end

local function box_closed()
  return not grid.typing()
end

-- The box's text, read by selecting and copying it. The player's clipboard
-- text is put back; anything else they had copied, such as an image, is lost.
local function typed_text()
  local kept = rb.clipboard.get()
  rb.clipboard.set("")
  rb.hid.combo("LShift+Home")
  rb.hid.combo("LCtrl+C")
  rb.sleep(SETTLE_MS)
  local text = rb.clipboard.get()
  -- unselect, so a key pressed from here on adds to the line, not replaces it
  rb.hid.combo("End")
  if kept then
    rb.clipboard.set(kept)
  end
  return text
end

local function submit(line)
  if grid.typing() then
    return "A text box is open: close it and press again"
  end
  if not wait_until(function()
    return #rb.input.keys() == 0
  end, RELEASE_MS) then
    return "Let go of every key and press again"
  end
  if left_wow then
    return "You left WoW, so nothing was sent"
  end
  rb.hid.combo("Enter")
  if not wait_until(grid.typing, BOX_MS) then
    return "The chat box did not open"
  end
  rb.system.type_text(line)
  rb.sleep(SETTLE_MS)
  -- A channel command such as "/p " never stays in the box: the game switches
  -- channel as its space is typed and keeps only the message. A command the
  -- game does not take that way, "/run" among them, stays whole.
  local typed = typed_text()
  if typed ~= line and typed ~= line:match("^/%S+ (.*)$") then
    rb.hid.combo("Escape")
    wait_until(box_closed, BOX_MS)
    return "A key was pressed while typing, so nothing was sent"
  end
  if left_wow then
    rb.hid.combo("Escape")
    wait_until(box_closed, BOX_MS)
    return "You left WoW, so nothing was sent"
  end
  rb.hid.combo("Enter")
  if not wait_until(box_closed, BOX_MS) then
    return "The chat box did not close"
  end
  return nil
end

local sending = false

-- Whether a line is on its way. The caller keeps its own keys out of the
-- game meanwhile.
function chat.sending()
  return sending
end

-- Sends chat lines in order, such as { "/p bye", "/run ..." }, stopping at
-- the first that does not go out. Coroutine only, and only once grid.chat()
-- has found the grid. Leaving WoW anywhere between the first line and the
-- last drops the rest, so the flag is cleared once per call, not per line.
-- Returns nil when all were sent, else why not, as a sentence for the player.
-- An error on the way is such a reason too: `sending` must not stay set
-- behind it.
function chat.send(lines)
  sending = true
  left_wow = false
  local ok, problem = pcall(function()
    for _, line in lines do
      local reason = submit(line)
      if reason then
        return reason
      end
    end
    return nil
  end)
  sending = false
  return if ok then problem else tostring(problem)
end

return chat

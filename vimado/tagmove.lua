-- vimado/tagmove.lua — tags across screens (#218, after vivid's vivace/cmd.moon
-- switch_tag_screen, tag_screen_only, switch_screen): plan the moves, the
-- runtime (vimado/modes/cmd.lua) applies them. Pure: no AwesomeWM requires.
--
-- state = { focused = screen index, primary = tag id (aux.primary_tag),
--           screens = { [i] = { { id =, selected = }, ... } } }
-- plan  = { moves = { { tag = id, screen = i }, ... } (in order),
--           selected = { [i] = { id, ... } } (the whole view of each screen
--           the plan touches), focus = screen index,
--           fill = { i, ... } (screens the moves leave without a line: the
--           runtime gives each a new one, viewed; a screen always has a line,
--           ADR 0015) }
-- nil: nothing to do (one screen, no primary tag, nothing to move).
local M = {}

local function next_screen(state, d)
  local n = #state.screens
  if n < 2 then return nil end
  return (state.focused - 1 + d) % n + 1
end

local function ids(tags, keep)
  local out = {}
  for _, t in ipairs(tags) do
    if keep(t) then out[#out + 1] = t.id end
  end
  return out
end

-- the selected ids of tags, else the first tag's (a screen keeps a view)
local function view(tags)
  local sel = ids(tags, function(t) return t.selected end)
  if #sel == 0 and tags[1] then sel = { tags[1].id } end
  return sel
end

-- the primary tag to the next screen, viewed there; focus follows
function M.to_next(state)
  local n = next_screen(state, 1)
  if not (n and state.primary) then return nil end
  local here = state.screens[state.focused]
  local left = {}
  for _, t in ipairs(here) do
    if t.id ~= state.primary then left[#left + 1] = t end
  end
  return {
    moves = { { tag = state.primary, screen = n } },
    selected = { [state.focused] = view(left), [n] = { state.primary } },
    focus = n,
    fill = #left == 0 and { state.focused } or {},
  }
end

-- every other tag of the focused screen to the next one; the primary stays
-- the only view here, the next screen keeps its own
function M.others_away(state)
  local n = next_screen(state, 1)
  if not (n and state.primary) then return nil end
  local moves = {}
  for _, t in ipairs(state.screens[state.focused]) do
    if t.id ~= state.primary then moves[#moves + 1] = { tag = t.id, screen = n } end
  end
  if #moves == 0 then return nil end
  local there = view(state.screens[n])
  if #there == 0 then there = { moves[1].tag } end
  return { moves = moves, selected = { [state.focused] = { state.primary }, [n] = there }, focus = state.focused,
    fill = {} }
end

-- every tag of the focused screen and the one d away trade places with
-- their selections; focus follows the focused screen's tags
function M.swap(state, d)
  local n = next_screen(state, d)
  if not n then return nil end
  local a, b = state.screens[state.focused], state.screens[n]
  local moves = {}
  for _, t in ipairs(a) do moves[#moves + 1] = { tag = t.id, screen = n } end
  for _, t in ipairs(b) do moves[#moves + 1] = { tag = t.id, screen = state.focused } end
  if #moves == 0 then return nil end
  -- a screen holds at least one line, so neither side ends up empty
  return { moves = moves, selected = { [state.focused] = view(b), [n] = view(a) }, focus = n, fill = {} }
end

-- awesome 4.3's tag.screen setter runs c:tags({t}) on every client of the
-- moved tag, so a client on several moved tags ends with only the last one.
-- before = { { client =, tags = { tag, ... } }, ... } (recorded before the moves);
-- now    = { tag_screen = { [tag] = screen index },
--            clients = { [client] = { screen = index, tags = { tag, ... } } } }
-- -> { { client =, tags = }, ... }: the clients to give tags back, each with
-- every recorded tag that is now on the client's screen. A client that has
-- them all, is gone, or has no recorded tag on its screen is left alone.
function M.restore(before, now)
  local out = {}
  for _, rec in ipairs(before) do
    local cur = now.clients[rec.client]
    if cur then
      local have, want = {}, {}
      for _, t in ipairs(cur.tags) do have[t] = true end
      local missing = false
      for _, t in ipairs(rec.tags) do
        if now.tag_screen[t] == cur.screen then
          want[#want + 1] = t
          if not have[t] then missing = true end
        end
      end
      if missing then out[#out + 1] = { client = rec.client, tags = want } end
    end
  end
  return out
end

-- moved = { { from = { screen, index }, to = { screen, index } }, ... }
-- (to: the index once every move is done) -> vimado::lines events
-- { { screen, at, delta }, ... }: every removal first, bottom-up per screen,
-- then every insertion top-down, so each event's index holds when it fires
-- (the jumplist shifts its entries by them)
function M.line_events(moved)
  local out, rm, add = {}, {}, {}
  for _, m in ipairs(moved) do
    rm[#rm + 1] = m.from
    add[#add + 1] = m.to
  end
  table.sort(rm, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] > b[2]) end)
  table.sort(add, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
  for _, r in ipairs(rm) do out[#out + 1] = { r[1], r[2], -1 } end
  for _, a in ipairs(add) do out[#out + 1] = { a[1], a[2], 1 } end
  return out
end

return M

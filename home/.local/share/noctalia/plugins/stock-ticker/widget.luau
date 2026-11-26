--!nonstrict
local Q = require("./quotes.luau")
local snapshot = noctalia.state.get("snapshot") or { rows = {} }
local index, rotated = 1, os.time()
local rotateSeconds = noctalia.getConfig("rotate_seconds") or 8

local function render()
  local rows = snapshot.rows or {}
  index = math.max(1, math.min(index, #rows))
  local q = rows[index]
  local text = "Markets · loading…"
  local color = "on_surface_variant"
  if q then
    if q.price then
      text = Q.label(q.symbol) .. "  " .. Q.price(q) .. "  " .. Q.change(q)
      if Q.stale(q, snapshot.interval or 300) then text = text .. " *" end
      color = Q.color(q)
    else
      text = Q.label(q.symbol) .. " · unavailable"
    end
  elseif not snapshot.refreshing then
    text = "Markets · set symbols"
  end
  barWidget.render(ui.row({ width = 196, gap = 6, align = "center" }, {
    ui.glyph({ name = "chart-line", size = 15, color = "primary" }),
    ui.label({ text = text, color = color, fontSize = 11, maxLines = 1, flexGrow = 1 }),
  }))
  local tooltip = { "Yahoo Finance · quotes may be delayed", "" }
  for _, row in ipairs(rows) do
    local line = Q.label(row.symbol) .. ": "
    if row.price then
      line = line .. Q.price(row) .. " " .. (row.currency or "") .. "  " .. Q.change(row)
      if Q.stale(row, snapshot.interval or 300) then line = line .. " [cached / stale]" end
    else
      line = line .. (row.error or "Loading")
    end
    table.insert(tooltip, line)
  end
  table.insert(tooltip, "\nClick: watchlist · Scroll: next/previous · Right-click: refresh\nMiddle-click: settings · * = cached / stale")
  barWidget.setTooltip(table.concat(tooltip, "\n"))
end

function update()
  if os.time() - rotated >= rotateSeconds then
    index = index % math.max(1, #(snapshot.rows or {})) + 1
    rotated = os.time()
  end
  render()
end

function onClick() noctalia.togglePanel("lorenzo/stock-ticker:watchlist") end
function onRightClick() noctalia.state.set("refresh_requested", noctalia.nowMs()) end
function onScroll(axis, steps, startsGesture)
  if axis ~= "vertical" or not startsGesture then return end
  index = (index - 1 + (steps > 0 and 1 or -1)) % math.max(1, #(snapshot.rows or {})) + 1
  rotated = os.time()
  render()
end
noctalia.state.watch("snapshot", function(value) snapshot = value or { rows = {} }; render() end)
noctalia.setUpdateInterval(1000)
render()

--!nonstrict
local Q = require("./quotes.luau")
local snapshot = noctalia.state.get("snapshot") or { rows = {} }

local function render()
  local rows = {}
  for _, q in ipairs(snapshot.rows or {}) do
    local details = q.error or "Loading quote…"
    if q.price then
      details = (q.currency or "") .. " · " .. (q.session or "Session unknown")
        .. " · Quote " .. noctalia.formatTime("%d %b %H:%M", q.time)
      if Q.stale(q, snapshot.interval or 300) then details = details .. " · CACHED / STALE" end
    end
    local symbol = q.symbol
    local children = {
      ui.row({ align = "center", gap = 8 }, {
        ui.column({ gap = 3, flexGrow = 1 }, {
          ui.label({ text = Q.label(symbol), fontWeight = "bold", fontSize = 15 }),
          ui.label({ text = Q.market(symbol) or q.name or symbol, maxLines = 1, fontSize = 11, color = "on_surface_variant" }),
        }),
        ui.column({ gap = 3, align = "end" }, {
          ui.label({ text = q.price and Q.price(q) or "—", fontSize = 16, fontWeight = "medium" }),
          ui.label({ text = q.price and Q.change(q) or "Unavailable", fontSize = 12, color = Q.color(q) }),
        }),
        ui.button({ glyph = "external-link", variant = "ghost", controlSize = "sm", tooltip = "Open on Yahoo Finance", onClick = function()
          noctalia.runAsync({ "xdg-open", "https://finance.yahoo.com/quote/" .. noctalia.string.urlEncode(symbol) .. "/" })
        end }),
      }),
      ui.label({ text = details, fontSize = 10, maxLines = 2, color = "on_surface_variant" }),
    }
    if q.price and q.error then
      table.insert(children, ui.label({ text = q.error, fontSize = 10, color = "error", maxLines = 2 }))
    end
    table.insert(rows, ui.column({ key = symbol, gap = 6, padding = 12, fill = "surface_container", radius = 10 }, children))
  end
  if #rows == 0 then
    table.insert(rows, ui.label({ text = "Add watchlist symbols in Settings.", color = "on_surface_variant" }))
  end
  panel.render(ui.column({ padding = 16, gap = 12, flexGrow = 1, fill = "surface", radius = 12 }, {
    ui.row({ gap = 8, align = "center" }, {
      ui.button({ glyph = "arrow-left", variant = "ghost", tooltip = "Back to Control Center", onClick = function()
        noctalia.runAsync({ "noctalia", "msg", "panel-open", "control-center", "home" })
      end }),
      ui.glyph({ name = "chart-line", color = "primary", size = 22 }),
      ui.label({ text = "Markets", fontSize = 20, fontWeight = "bold", flexGrow = 1 }),
      ui.button({ glyph = "refresh", variant = "ghost", enabled = not snapshot.refreshing, tooltip = "Refresh quotes", onClick = function()
        noctalia.state.set("refresh_requested", noctalia.nowMs())
      end }),
      ui.button({ glyph = "settings", variant = "ghost", tooltip = "Watchlist settings", onClick = function() noctalia.openSettings() end }),
      ui.button({ glyph = "x", variant = "ghost", tooltip = "Close", onClick = function() noctalia.togglePanel("lorenzo/stock-ticker:watchlist") end }),
    }),
    ui.label({ text = snapshot.refreshing and "Updating quotes…" or "Daily change · regular-session prices", fontSize = 12, color = "on_surface_variant" }),
    ui.scroll({ gap = 8, flexGrow = 1 }, rows),
    ui.label({ text = "Yahoo Finance · may be delayed · refresh every " .. tostring(snapshot.interval or 300) .. "s\nQuote times shown in local time. * on the bar means cached / stale.", fontSize = 10, maxLines = 2, color = "on_surface_variant" }),
  }))
end

function onOpen() snapshot = noctalia.state.get("snapshot") or snapshot; render() end
function update() render() end
noctalia.state.watch("snapshot", function(value) snapshot = value or { rows = {} }; render() end)
noctalia.setUpdateInterval(5000)
render()

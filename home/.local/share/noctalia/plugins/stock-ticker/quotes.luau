--!nonstrict
-- Pure quote parsing and formatting, shared by the service and views.
local M = {}
local aliases = {
  ["^GSPC"] = "S&P 500", ["^IXIC"] = "NASDAQ", ["^DJI"] = "DOW",
  ["000001.SS"] = "Shanghai Composite", ["^N225"] = "Nikkei 225",
  ["^HSI"] = "Hang Seng", ["^NSEI"] = "Nifty 50", ["^GSPTSE"] = "TSX Composite",
  ["^FTSE"] = "FTSE 100", ["^FCHI"] = "CAC 40", ["^GDAXI"] = "DAX",
  ["^SSMI"] = "SMI", ["^TWII"] = "TAIEX", ["^KS11"] = "KOSPI",
  ["^AXJO"] = "ASX 200", ["^TASI.SR"] = "Tadawul All Share",
  ["^AEX"] = "AEX", ["FTSEMIB.MI"] = "FTSE MIB", ["^BVSP"] = "Ibovespa", ["^IBEX"] = "IBEX 35",
}
local markets = {
  ["^GSPC"] = "United States", ["000001.SS"] = "Mainland China", ["^N225"] = "Japan",
  ["^HSI"] = "Hong Kong", ["^NSEI"] = "India", ["^GSPTSE"] = "Canada",
  ["^FTSE"] = "United Kingdom", ["^FCHI"] = "France", ["^GDAXI"] = "Germany",
  ["^SSMI"] = "Switzerland", ["^TWII"] = "Taiwan", ["^KS11"] = "South Korea",
  ["^AXJO"] = "Australia", ["^TASI.SR"] = "Saudi Arabia", ["^AEX"] = "Netherlands",
  ["FTSEMIB.MI"] = "Italy", ["^BVSP"] = "Brazil", ["^IBEX"] = "Spain",
}

function M.symbols(raw)
  local symbols, seen = {}, {}
  for token in tostring(raw or ""):gmatch("[^,%s;]+") do
    local symbol = token:upper()
    if #symbol <= 24 and symbol:match("^[%w%^%.%=%-]+$") and not seen[symbol] and #symbols < 32 then
      seen[symbol] = true
      table.insert(symbols, symbol)
    end
  end
  return symbols
end

function M.label(symbol)
  return aliases[symbol] or symbol
end

function M.market(symbol)
  return markets[symbol]
end

local function finite(value)
  return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function M.parse(data, symbol, now)
  local chart = type(data) == "table" and data.chart
  local result = type(chart) == "table" and type(chart.result) == "table" and chart.result[1]
  local meta = type(result) == "table" and result.meta
  if type(meta) ~= "table" or not finite(meta.regularMarketPrice) or meta.regularMarketPrice <= 0
      or not finite(meta.regularMarketTime) then
    return nil, "No quote for this symbol"
  end
  local previous = meta.previousClose or meta.chartPreviousClose
  local percent = meta.regularMarketChangePercent
  if not finite(percent) then
    percent = finite(previous) and previous > 0 and (meta.regularMarketPrice / previous - 1) * 100 or nil
  end
  local period = type(meta.currentTradingPeriod) == "table" and meta.currentTradingPeriod.regular
  local session = "Session unknown"
  if type(period) == "table" and finite(period.start) and finite(period["end"]) then
    session = now >= period.start and now < period["end"] and "Regular session" or "Outside regular session"
  end
  local decimals = finite(meta.priceHint) and math.max(0, math.min(4, math.floor(meta.priceHint))) or 2
  return {
    symbol = symbol, name = meta.shortName or meta.longName or symbol,
    price = meta.regularMarketPrice, percent = percent,
    currency = meta.currency or "", decimals = decimals,
    time = meta.regularMarketTime, fetched = now, session = session,
  }
end

function M.price(quote)
  return string.format("%." .. tostring(quote.decimals or 2) .. "f", quote.price)
end

function M.change(quote)
  if not finite(quote.percent) then return "—" end
  return string.format("%+.2f%%", quote.percent)
end

function M.color(quote)
  if not finite(quote.percent) or quote.percent == 0 then return "on_surface_variant" end
  return quote.percent > 0 and "#b7ce9b" or "#e6a399"
end

function M.stale(quote, interval)
  return quote.error ~= nil or os.time() - (quote.fetched or 0) > interval * 2
end

return M

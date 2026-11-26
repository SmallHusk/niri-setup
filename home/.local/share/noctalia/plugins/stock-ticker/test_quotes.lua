-- Runs with Lua 5.4; production entry scripts use the compatible Luau subset.
local root = assert(arg[1])
local Q = dofile(root .. "/quotes.luau")
local now = 1000
os.time = function() return now end
local function payload(price, percent, previous)
  return { chart = { result = {{ meta = {
    regularMarketPrice = price, regularMarketChangePercent = percent,
    chartPreviousClose = previous, regularMarketTime = 990, currency = "USD",
    currentTradingPeriod = { regular = { start = 900, ["end"] = 1100 } },
  } }} } }
end
local symbols = Q.symbols("aapl, AAPL; ^GSPC MSFT,ENI.MI,EURUSD=X,bad/invalid")
assert(#symbols == 5 and symbols[1] == "AAPL" and symbols[5] == "EURUSD=X")
local globalSymbols = Q.symbols("^GSPC,000001.SS,^N225,^HSI,^NSEI,^GSPTSE,^FTSE,^FCHI,^GDAXI,^SSMI,^TWII,^KS11,^AXJO,^TASI.SR,^AEX,FTSEMIB.MI,^BVSP,^IBEX")
assert(#globalSymbols == 18, "Global watchlist must not be truncated")
local seenMarkets = {}
for _, symbol in ipairs(globalSymbols) do
  local market = assert(Q.market(symbol), "Every global index needs a market label")
  assert(not seenMarkets[market], "Only one index per market")
  assert(Q.label(symbol) ~= symbol, "Every global index needs a readable name")
  seenMarkets[market] = true
end
local q = assert(Q.parse(payload(110, nil, 100), "AAPL", now))
assert(math.abs(q.percent - 10) < 0.0001 and q.session == "Regular session")
q = assert(Q.parse(payload(110, -2.5, 100), "AAPL", now))
assert(q.percent == -2.5 and Q.change(q) == "-2.50%")
assert(Q.price(q) == "110.00" and not Q.stale(q, 300))
assert(Q.parse(payload(0, 1, 100), "BAD", now) == nil)
assert(Q.parse({ chart = { error = {} } }, "BAD", now) == nil)
assert(Q.parse(nil, "BAD", now) == nil)
q = assert(Q.parse(payload(110, nil, nil), "AAPL", now))
assert(q.percent == nil and Q.change(q) == "—")
now = 1701
assert(Q.stale(q, 300))

-- Exercise the actual service with asynchronous HTTP callbacks and a fake clock.
local state, queue, attempts, written = {}, {}, 0, 0
local mock = {
  getConfig = function(key) return ({ symbols = "AAPL,MSFT", refresh_seconds = 300 })[key] end,
  pluginDataDir = function() return "/test" end,
  readFile = function() return nil end,
  writeFile = function() written = written + 1; return true end,
  json = { decode = function(body) return body end, encode = function(value) return value end },
  string = { urlEncode = function(value) return value end },
  state = {
    set = function(key, value) state[key] = value end,
    get = function(key) return state[key] end,
    watch = function() end,
  },
  setUpdateInterval = function() end,
  http = function(_, callback) attempts = attempts + 1; queue[#queue + 1] = callback; return true end,
}
local env = setmetatable({ noctalia = mock, require = function() return Q end }, { __index = _G })
assert(loadfile(root .. "/service.luau", "t", env))()
local function respond(status, body)
  local cb = table.remove(queue, 1)
  assert(cb, "Expected pending HTTP request")
  cb({ ok = status == 200, status = status, body = body })
end
assert(attempts == 1 and state.snapshot.refreshing)
respond(200, payload(110, 10, 100))
respond(200, payload(200, -1, 202))
assert(attempts == 2 and not state.snapshot.refreshing and written == 1)
assert(state.snapshot.rows[1].price == 110 and state.snapshot.rows[2].price == 200)
env.onIpc("refresh")
assert(attempts == 2, "Repeated manual refresh must be throttled")
now = now + 301
env.update()
respond(503, nil)
respond(200, "invalid JSON")
assert(state.snapshot.rows[1].price == 110 and state.snapshot.rows[1].error)
assert(state.snapshot.rows[2].price == 200 and state.snapshot.rows[2].error)
now = now + 301
env.update()
local beforeRateLimit = attempts
respond(429, nil)
assert(attempts == beforeRateLimit and not state.snapshot.refreshing)
now = now + 31
env.onIpc("refresh")
assert(attempts == beforeRateLimit, "Manual refresh must respect rate-limit backoff")
now = now + 868
env.update()
assert(attempts == beforeRateLimit, "HTTP 429 must back off at least 900 seconds")
now = now + 1
env.update()
assert(attempts == beforeRateLimit + 1)
respond(200, payload(120, 20, 100))
respond(200, payload(205, 1.5, 202))
assert(state.snapshot.rows[1].error == nil and state.snapshot.rows[1].price == 120)
print("PASS: symbol validation, quote parsing, daily baseline, missing data, staleness, shared fetching, cache retention, refresh throttle, HTTP 429 backoff, recovery")

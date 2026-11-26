--!nonstrict
local Q = require("./quotes.luau")
local symbols = Q.symbols(noctalia.getConfig("symbols"))
local interval = math.max(60, noctalia.getConfig("refresh_seconds") or 300)
local quotes = {}
local busy, nextFetch, lastAttempt = false, 0, 0
local retryAfter = 0
local dataDir = noctalia.pluginDataDir()
local cachePath = dataDir and dataDir .. "/quotes.json"
local cached = cachePath and noctalia.readFile(cachePath)
if cached then
  local decoded = noctalia.json.decode(cached)
  if type(decoded) == "table" then
    for _, symbol in ipairs(symbols) do
      local q = decoded[symbol]
      if type(q) == "table" and type(q.price) == "number" and q.price > 0 and type(q.fetched) == "number" then
        quotes[symbol] = q
      end
    end
  end
end

local function publish()
  local rows = {}
  for _, symbol in ipairs(symbols) do
    table.insert(rows, quotes[symbol] or { symbol = symbol, error = "Waiting for first quote" })
  end
  noctalia.state.set("snapshot", { rows = rows, refreshing = busy, interval = interval })
end

local function save()
  if cachePath then
    local encoded = noctalia.json.encode(quotes)
    if encoded then noctalia.writeFile(cachePath, encoded) end
  end
end

local function refresh()
  if busy or os.time() < retryAfter or os.time() - lastAttempt < 30 then return end
  busy, lastAttempt = true, os.time()
  nextFetch = lastAttempt + interval
  publish()
  local index = 0
  local fetchNext
  fetchNext = function()
    index = index + 1
    local symbol = symbols[index]
    if not symbol then
      busy = false
      save()
      publish()
      return
    end
    local function fail(message)
      local q = quotes[symbol] or { symbol = symbol }
      q.error = message
      quotes[symbol] = q
    end
    local accepted = noctalia.http({
      url = "https://query1.finance.yahoo.com/v8/finance/chart/" .. noctalia.string.urlEncode(symbol) .. "?interval=1d&range=1d",
      headers = { "Accept: application/json", "User-Agent: Mozilla/5.0" },
    }, function(response)
      if response.ok and response.status == 200 then
        local data = noctalia.json.decode(response.body)
        local q, err = Q.parse(data, symbol, os.time())
        if q then quotes[symbol] = q else fail(err) end
      else
        fail(response.status == 429 and "Rate limited; retrying later" or "Quote unavailable (HTTP " .. tostring(response.status or 0) .. ")")
      end
      publish()
      if response.status == 429 then
        -- Stop this batch instead of sending more requests into a rate limit.
        for n = index + 1, #symbols do
          local q = quotes[symbols[n]] or { symbol = symbols[n] }
          q.error = "Rate limited; retrying later"
          quotes[symbols[n]] = q
        end
        nextFetch = os.time() + math.max(interval, 900)
        retryAfter = nextFetch
        busy = false
        save()
        publish()
      else
        fetchNext()
      end
    end)
    if not accepted then
      fail("Network request could not start")
      publish()
      fetchNext()
    end
  end
  fetchNext()
end

function update()
  if not busy and os.time() >= nextFetch then refresh() end
end

function onIpc(event)
  if event == "refresh" then refresh()
  elseif event == "diagnostics" then
    noctalia.log(noctalia.json.encode(noctalia.state.get("snapshot")) or "No snapshot")
  end
end

noctalia.state.watch("refresh_requested", function() refresh() end)
noctalia.setUpdateInterval(1000)
publish()
refresh()

Stock Ticker for Noctalia 5.4.1+

Click the chart icon beside Notes in the top-right bar pill to open the watchlist.
Right-click that icon for watchlist settings. It shows no prices in the bar.
Control Center > Home > Markets also opens the same watchlist.
Right-click Markets, or use the watchlist gear, for watchlist settings.
The watchlist back arrow returns to Control Center Home.
The Markets tile uses the former Power Profile shortcut slot; power controls
remain available in the Control Center Power tab.

Control Center shortcut: lorenzo/stock-ticker:markets
Optional bar widget (not placed): lorenzo/stock-ticker:ticker
For optional bar use: click opens the watchlist, scroll changes symbol,
right-click refreshes, and middle-click opens widget settings.

Settings > Plugins > Stock Ticker > gear:
  symbols: comma-separated Yahoo Finance symbols (up to 32)
  refresh_seconds: 300 by default, minimum 60
  rotate_seconds: 8 by default

Default global watchlist: one benchmark for each of 18 major markets.
This is a fixed selection, not a live market-cap ranking.
  United States: S&P 500 (^GSPC)
  Mainland China: Shanghai Composite (000001.SS)
  Japan: Nikkei 225 (^N225)
  Hong Kong: Hang Seng (^HSI)
  India: Nifty 50 (^NSEI)
  Canada: TSX Composite (^GSPTSE)
  United Kingdom: FTSE 100 (^FTSE)
  France: CAC 40 (^FCHI)
  Germany: DAX (^GDAXI)
  Switzerland: SMI (^SSMI)
  Taiwan: TAIEX (^TWII)
  South Korea: KOSPI (^KS11)
  Australia: ASX 200 (^AXJO)
  Saudi Arabia: Tadawul All Share (^TASI.SR)
  Netherlands: AEX (^AEX)
  Italy: FTSE MIB (FTSEMIB.MI)
  Brazil: Ibovespa (^BVSP)
  Spain: IBEX 35 (^IBEX)
Examples: ENI.MI, VWCE.DE, EURUSD=X, ^FTSE.

Data source: https://query1.finance.yahoo.com/v8/finance/chart/<symbol>?interval=1d&range=1d
Public Yahoo Finance endpoint, no account/API key. It is unofficial and has no
availability guarantee. Quotes may be delayed. These are regular-session prices,
not streaming or pre/post-market quotes. The panel shows each quote's timestamp
and currency. Daily change uses regularMarketChangePercent when supplied,
otherwise the previous close from a one-day chart (never a multi-day baseline).

One background service fetches for all monitors. Successful quotes are cached
under Noctalia's per-plugin data directory; failed refreshes retain and mark
old quotes stale. HTTP 429 stops the batch and backs off at least 15 minutes.
Manual refreshes are throttled to once per 30 seconds. Offline mode is respected.

Disable: noctalia msg plugins disable lorenzo/stock-ticker
Diagnostics: noctalia msg plugin lorenzo/stock-ticker:quotes all diagnostics

Development reference:
https://docs.noctalia.dev/noctalia/v5.4.1/plugins/development/

--!nonstrict
-- Control Center entry point; no bar widget is required.
shortcut.setLabel("Markets")
shortcut.setIcon("chart-line")
shortcut.setActive(false)
shortcut.setEnabled(true)

function onClick()
  noctalia.togglePanel("lorenzo/stock-ticker:watchlist")
end

function onRightClick()
  noctalia.openSettings()
end

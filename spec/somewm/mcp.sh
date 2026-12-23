# shellcheck shell=bash disable=SC2154 # log: spec/somewm/run.sh's
# spec/somewm/mcp.sh — vimado's MCP tools on somewm's APIs (#399), sourced by
# spec/somewm/run.sh (ev, log): mcp_kept runs once the probe client is up.
# The ported tools answer through vimado's socket: window ids are somewm's
# client ids, the widget tree is Clay's solved tree, the rules and keys come
# from ruled.client and somewm's awful.key, the screenshot crops
# root.content(). The dev tier needs a nested session, so its handlers run
# in-process: send_keys and a screenshot_diff snapshot (set_screen_size and
# fake_screen: spec/somewm/screens.sh).

# $1: the requests (tools/call lines); prints their replies, one per line
mcp_session() {
  local sock
  sock=$(compgen -G "${log%/log}/runtime/vimado/mcp-*.sock") || {
    echo "no vimado MCP socket" >&2
    return 1
  }
  {
    printf '%s\n' '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"somewm"}}}' \
      '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    printf '%s\n' "$1"
    sleep 2
  } | timeout 10 socat - UNIX-CONNECT:"$sock" |
    jq -c 'select(.id > 0)'
}
# $1: id, $2: tool, $3: arguments (JSON)
mcp_req() { printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"%s","arguments":%s}}' "$1" "$2" "${3:-{\}}"; }

# $1: what, $2: got, $3: want
mcp_eq() { [[ $2 == "$3" ]] || {
  echo "$1: got '$2', want '$3'"
  return 1
}; }

mcp_kept() {
  local id out r bar
  id=$(ev 'return client.get()[1].id')
  bar=$(ev 'local b = screen[1].mywibar return b.width .. "x" .. b.height')
  out=$(mcp_session "$(
    mcp_req 1 list_windows
    echo
    mcp_req 2 focus_window "{\"id\":$id}"
    echo
    mcp_req 3 vimado_widget_tree '{"bar":"wibar"}'
    echo
    mcp_req 4 vimado_widget_tree '{"bar":"sidebar","id":"num"}'
    echo
    mcp_req 5 vimado_widget_tree "{\"bar\":\"titlebar\",\"window\":$id}"
    echo
    mcp_req 6 list_keys
    echo
    mcp_req 7 list_rules
    echo
    mcp_req 8 screenshot "{\"target\":\"window\",\"id\":$id}"
    echo
    mcp_req 9 screenshot '{"target":"wibar"}'
    echo
    mcp_req 10 vimado_notify '{"text":"icon","icon":"archlinux-logo"}'
    echo
    mcp_req 11 vimado_notify '{"text":"no icon","icon":"vimado-no-such-icon"}'
  )") || return 1
  # $1: id -> its reply's content: texts, an image as its type, " | " between
  text() {
    jq -r "select(.id == $1) | (if .result.isError then \"ERR \" else \"\" end)
      + (.result.content | map(.text // (\"image \" + .mimeType)) | join(\" | \"))" <<<"$out"
  }
  mcp_eq "list_windows: the probe by somewm's client id" \
    "$(text 1 | jq -c "[.windows[] | [.id, .class]]")" "[[$id,\"probe.py\"]]" || return 1
  mcp_eq "focus_window by id" "$(text 2 | jq -c '[.id, .focused]')" "[$id,true]" || return 1
  # widget names as 4.3 gives them; the root (manga: the focus rule's margin) as tall as the bar
  mcp_eq "vimado_widget_tree: the wibar" \
    "$(text 3 | jq -c '[.root.name, .root.height == .geometry.height, ([.. | objects | select(.font != null)] | length > 0), .truncated]')" \
    '["wibox.container.margin",true,true,false]' || return 1
  mcp_eq "vimado_widget_tree: a sidebar subtree by id" \
    "$(text 4 | jq -c '[.root.id, (.nodes < 10), (.root.text | test("^[0-9]$"))]')" '["num",true,true]' || return 1
  # bar tabs (#701) leave a tiled client's head hidden, but the probe is a
  # GUI client: its top titlebar shows, holding the inset mat (#712)
  mcp_eq "vimado_widget_tree: the probe's titlebar" \
    "$(text 5 | jq -c '[.window, .visible, .nodes > 1, .root.width > 0]')" "[$id,true,true,true]" || return 1
  mcp_eq "list_keys: mod + the normal key, no conflicts" \
    "$(text 6 | jq -c '[([.keys[] | select(.combo == "Mod4+j") | [.scope, .modal.mode]] | .[0]), .conflicts]')" \
    '[["global","normal"],[]]' || return 1
  mcp_eq "list_rules: the catch-all from ruled.client" \
    "$(text 7 | jq -c '.rules[0] | [.properties.keys, .callback]')" '[[],false]' || return 1
  r=$(text 8)
  [[ $r == "image image/png | window "* ]] || {
    echo "screenshot window: $r"
    return 1
  }
  mcp_eq "screenshot: the wibar" "$(text 9)" "image image/png | wibar $bar" || return 1
  # no awful.util on somewm: the icon lookup goes through compat (#503)
  mcp_eq "vimado_notify: an icon found in /usr/share/pixmaps" \
    "$(text 10 | jq -c '.icon_found')" true || return 1
  mcp_eq "vimado_notify: an unknown icon" "$(text 11 | jq -c '.icon_found')" false || return 1

  # (eval takes one line)
  r='local t = {} for _, x in ipairs(require("vimado.mcp.tools.dev")) do t[x.name] = x.handler end
    local k = t.send_keys({ keys = { "Mod4+#10" } }) local d = t.screenshot_diff({ target = "wibar", save = "somewm" })
    return table.concat({ k.ok and k.result.sent[1].description or tostring(k.error),
      d.ok and (d.result.saved .. " " .. d.result.size.width .. "x" .. d.result.size.height) or tostring(d.error) }, "|")'
  r=$(ev "${r//$'\n'/ }")
  mcp_eq "the dev tools in-process" "$r" \
    "view tag 1|snap/somewm $bar"
}

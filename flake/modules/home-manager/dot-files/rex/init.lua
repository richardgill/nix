local prefix = "f12>"

-- Scripts/pi always passes --models, which the built-in pi resume rule would otherwise reject as flags_differ.
rex.set("resume.trust.pi.flags.--models", { action = "keep", values = 1 })

-- Bypass the macOS pane.close shortcut bug: https://discord.com/channels/1546797889009881158/1564039750359195830
rex.action {
  name = "kill_focused_pane",
  title = "Kill Focused Pane",
  run = function(ctx)
    if not ctx.session_id or not ctx.block_id then return end
    return rex.call("block.close", { session_id = ctx.session_id, block_id = ctx.block_id })
  end,
}

rex.action {
  name = "confirm_kill_session",
  title = "Kill Session…",
  run = function(ctx)
    if not ctx.session_id then return end

    local target = { session_id = ctx.session_id }
    local session = rex.call("session.view", target)
    local choice = rex.ui.pick {
      title = ("Kill session %q?"):format(session.label or ctx.session_id),
      items = {
        { id = "cancel", title = "Cancel" },
        { id = "kill", title = "Kill session", subtitle = "Closes all panes in this session" },
      },
    }
    if choice == "kill" then return rex.call("session.destroy", target) end
  end,
}

rex.action {
  name = "open_session_picker",
  title = "Pick Session or Folder",
  run = function(ctx)
    if not ctx.session_id then return end

    local client_id = ctx.client_id
    if ctx.server then
      -- The app has a different client ID on each server it connects to.
      local attached, err = rex.call("session.attach", { session_id = ctx.session_id })
      if not attached then error(err, 0) end
      client_id = attached.client_id
    end
    if not client_id then error("Rex did not identify the app that opened the picker.", 0) end

    return rex.call("session.new_layer", {
      session_id = ctx.session_id,
      window_id = ctx.window_id,
      bounds = { 0.01, 0.01, 0.98, 0.98 },
      focus = true,
      layout = { block = {
        flavor = "com.superlogical.terminal.shell",
        label = "Session picker",
        options = {
          command = {
            "sh", "-c", 'exec "$HOME/Scripts/rex-session-picker" "$@"',
            "rex-picker", ctx.block_id or "", client_id,
          },
          exit = { quick_exit_threshold_ms = 0 },
        },
      } },
    })
  end,
}

rex.bind(prefix .. "c", "client.tab.new")
rex.bind(prefix .. "h", "pane.split", { direction = "right" })
rex.bind(prefix .. "v", "pane.split", { direction = "down" })
rex.bind(prefix .. "x", "kill_focused_pane")
rex.bind(prefix .. "q", "confirm_kill_session")
rex.bind(prefix .. "f", "open_session_picker")
rex.bind(prefix .. "shift+r", "client.config.reload")
rex.bind(prefix .. "shift+;", "client.palette.toggle")
rex.bind(prefix .. "f12", "pane.send_key", { key = "f12" })

rex.bind(prefix .. "left", "client.tab.move.backward")
rex.bind(prefix .. "right", "client.tab.move.forward")
rex.bind("alt+shift+left", "client.tab.previous")
rex.bind("alt+shift+right", "client.tab.next")

for index = 1, 9 do
  rex.bind(prefix .. tostring(index), "client.tab.goto", { index = index })
end
rex.bind(prefix .. "0", "client.tab.goto", { index = 10 })

-- Colemak-DH left-hand home row, then b: the same tab keys as tmux-session-picker.
for index, key in ipairs({ "a", "r", "s", "t", "g", "b" }) do
  rex.bind(prefix .. key, "client.tab.goto", { index = index })
end

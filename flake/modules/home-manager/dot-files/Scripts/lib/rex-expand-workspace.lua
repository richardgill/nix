local args = rex.args
local added = {}

local function call(method, params)
  params.session_id = args.session_id
  return assert(rex.call(method, params))
end

local function expand()
  for index, tab in ipairs(args.tabs) do
    if index ~= args.editor_index then
      tab.focus = false
      -- Record a tab only once it exists, so the rollback closes confirmed IDs and never an empty one.
      added[index] = assert(call("session.new_window", tab).window_id)
    end
  end

  call("session.set_window_label", {
    window_id = args.editor_window,
    label = args.tabs[args.editor_index].window_label,
  })
  return added[args.landing_index] or args.editor_window
end

local ok, result = pcall(expand)
if not ok then
  -- If setup fails, only close tabs this invocation added so a retry can start cleanly.
  for _, window_id in pairs(added) do
    rex.call("session.close_window", { session_id = args.session_id, window_id = window_id })
  end
  error(result, 0)
end
return result

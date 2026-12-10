# The only window we may close is the one in this private ownership record.
umask 077
unset REX_SERVER REX_BLOCK

owner="$state_dir/owned-tab"
lock="$XDG_RUNTIME_DIR/$name.lock"
rex=(rex --autostart=false)

fail() { echo "$name: $*" >&2; exit 1; }

save_owner() {
  printf '%s %s %s %s\n' "$session" "$window" "$block" "$ticket" > "$owner.tmp" &&
    mv -f "$owner.tmp" "$owner"
}

recover_owner() {
  session='' window='' block='' ticket='' found_window='' label=''
  [[ -f "$owner" ]] || return 0
  read -r session window block ticket < "$owner" || return 1

  local sessions exists windows match focused_block
  sessions=$("${rex[@]}" ls --json) || return 1
  exists=$(jq -er --arg id "$session" 'any(.sessions[]; .session_id == $id) | tostring' <<< "$sessions") || return 1
  [[ "$exists" == true ]] || return 0

  windows=$("${rex[@]}" window ls -s "$session" --json) || return 1
  match=$(jq -er --arg id "$window" --arg ticket "$ticket" '
    [.windows[] | select(.window_id == $id or ($id == "-" and .label == $ticket))
      | [.window_id, (.focused_block_id // "-"), .label]]
    | if length > 1 then error("ambiguous owner") else .[0] // [] | @tsv end
  ' <<< "$windows") || return 1
  [[ -n "$match" ]] || return 0

  IFS=$'\t' read -r found_window focused_block label <<< "$match"
  if [[ "$window" == "-" ]]; then
    window=$found_window block=$focused_block
    save_owner || return 1
  fi
}

close_owner() {
  if [[ -n "$found_window" ]]; then
    "${rex[@]}" window close -s "$session" "$found_window" || return 1
  fi
  rm -f "$owner" && found_window=''
}

# Invoked by the signal trap below.
# shellcheck disable=SC2329
stop() {
  if [[ -f "$owner" ]] && ! (recover_owner && close_owner); then
    echo "$name: could not close owned tab; retaining its record" >&2
  fi
  exit 0
}

create_tab() {
  local sessions created ids
  sessions=$("${rex[@]}" ls --json)
  session=$(jq -er '[.sessions[] | select(.label == "code") | .session_id] | select(length == 1) | .[0]' <<< "$sessions") ||
    fail "expected one Rex session named code; retrying. If absent, run: rex --autostart=false new code -c \"$HOME/code\""
  # Record a unique staging label before the RPC so a lost reply cannot orphan the tab.
  ticket="$tab_label-starting-$(< /proc/sys/kernel/random/uuid)"
  window=- block=- label=$ticket
  save_owner
  created=$("${rex[@]}" window new -s "$session" "$ticket" --json --focus=false --interactive \
    -c "$workspace" --env XDG_RUNTIME_DIR -- "$launcher")
  ids=$(jq -er '[.window_id, .block_ids[0]] | select(all(type == "string" and length > 0)) | @tsv' <<< "$created")
  read -r window block <<< "$ids"
  save_owner
}

bridge_running() {
  [[ -n "$found_window" && "$block" != "-" ]] || return 1
  local blocks exists process pid locks holds_lock
  blocks=$("${rex[@]}" block ls -s "$session" --json) || return 2
  exists=$(jq -er --arg id "$block" 'any(.blocks[]; .block_id == $id) | tostring' <<< "$blocks") || return 2
  [[ "$exists" == true ]] || return 1
  process=$("${rex[@]}" block call -b "$block" process) || return 2
  pid=$(jq -er 'if .child == null and .last_exit != null then 0 else (.child.pid | numbers) end' <<< "$process") || return 2
  [[ "$pid" != 0 ]] || return 1

  # Rex can restore the tab as a plain shell. Only the bridge launcher owns this lock.
  locks=$(lslocks --pid "$pid" --json --notruncate --output PATH) || return 2
  holds_lock=$(jq -er --arg lock "$lock" 'any(.locks[]; .path == $lock) | tostring' <<< "$locks") || return 2
  [[ "$holds_lock" == true ]]
}

reconcile_owner() {
  recover_owner || return 1
  local status=0
  bridge_running || status=$?
  case "$status" in
    0) return 0 ;;
    1) close_owner ;;
    *) return 1 ;;
  esac
}

mkdir -p "$workspace" "$state_dir"
trap 'stop' TERM INT

reconcile_owner || fail "could not check the owned Rex terminal; retaining it"
if [[ -z "$found_window" ]]; then
  preflight
  flock --nonblock --close "$lock" true ||
    fail "the bridge lock is held; waiting for the other poller to stop"
  create_tab
fi

if [[ "$label" != "$tab_label" ]]; then
  "${rex[@]}" window rename -s "$session" "$window" "$tab_label"
fi
echo "$name: supervising $window ($block)" >&2
# Use Bash wait so systemd's TERM interrupts the wait and runs our cleanup trap.
"${rex[@]}" wait -s "$session" "$block" &
status=0
wait "$!" || status=$?
echo "$name: terminal wait ended (status $status), retrying" >&2
# Close a dead tab before backoff, but keep ownership over a disconnect.
reconcile_owner || echo "$name: could not check the owned Rex terminal; retaining it" >&2
exit 1

# Sourced by install.sh and install-phone.sh. Over SSH (a build Mac reached
# from another computer) codesign fails with errSecInternalComponent, even after
# unlocking the keychain in an SSH session. A tmux session started at login is in
# the logged-in session, so a script run through it can sign. This
# runs the calling script again that way and shows its output here.
# Usage: in_logged_in_session /full/path/to/script.sh "$@"
in_logged_in_session() {
  [[ -n "${MURMUR_IN_SESSION:-}" ]] && return 0
  # Not over SSH and the keychain is open: sign right here.
  if [[ -z "${SSH_CONNECTION:-}" ]] && security show-keychain-info ~/Library/Keychains/login.keychain-db >/dev/null 2>&1; then
    return 0
  fi
  if ! command -v tmux >/dev/null || ! tmux has-session 2>/dev/null; then
    echo "Signing doesn't work over SSH, and there is no logged-in tmux session to sign in."
    echo "Log in on this Mac (or start Remote Control), then try again."
    exit 1
  fi
  local script="$1"; shift
  local name="vesper-$$" log="$(mktemp)" exit_status="$(mktemp)"
  local command="MURMUR_IN_SESSION=1 ${(q)script} ${(j: :)${(q)@}} >${(q)log} 2>&1; echo \$? >${(q)exit_status}"
  echo "Running in the logged-in session, so signing works…"
  tmux new-session -d -s "$name" -c "$PWD" "$command"
  tail -n +1 -f "$log" &
  local tailer=$!
  # Stopping here (Ctrl-C) stops the run in tmux too, and tidies up.
  trap "kill $tailer 2>/dev/null; tmux kill-session -t '=$name' 2>/dev/null; rm -f ${(q)log} ${(q)exit_status}" EXIT
  trap 'exit 130' INT TERM
  # The tmux session ends when the script does, however it ends.
  while tmux has-session -t "=$name" 2>/dev/null; do sleep 1; done
  sleep 1
  local result="$(<"$exit_status")"
  exit "${result:-1}"
}

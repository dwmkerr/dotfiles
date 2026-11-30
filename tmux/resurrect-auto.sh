#!/usr/bin/env bash
# Saves and restores tmux servers with tmux-resurrect, one snapshot folder per
# server, named after its socket (tmux -L <name>).
#
# This replaces tmux-continuum, whose autosave and auto-restore both switch off
# whenever any other tmux server is running. With one server per identity that
# meant only the first server to start was ever saved or restored.
#
#   resurrect-auto.sh init      run from tmux.conf: set the folder, restore once
#   resurrect-auto.sh save-all  save every running server (launchd, sleep)
set -u

base_dir="$HOME/.local/share/tmux/resurrect"
self="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"

resurrect_dir() {
    local name
    name="$(basename "$1")"
    # The default socket keeps the original flat folder so its older saves
    # still restore.
    if [ "$name" = "default" ]; then
        echo "$base_dir"
    else
        echo "$base_dir/$name"
    fi
}

pane_count() {
    tmux -S "$1" list-panes -a 2>/dev/null | wc -l | tr -d ' '
}

cmd_init() {
    local socket="${TMUX%%,*}"
    if [ -z "$socket" ]; then
        echo "resurrect-auto: init must run from tmux.conf" >&2
        exit 1
    fi
    tmux set-option -g @resurrect-dir "$(resurrect_dir "$socket")"

    # Server options die with the server, so this is unset only on the first
    # load of tmux.conf. Reloading the config never restores.
    if [ -z "$(tmux show-option -gqv @resurrect-auto-init)" ]; then
        tmux set-option -g @resurrect-auto-init 1
        "$self" restore "$socket" </dev/null >/dev/null 2>&1 &
    fi
}

cmd_restore() {
    local socket="$1" script=""
    [ -e "$(resurrect_dir "$socket")/last" ] || exit 0

    # tmux.conf loads before new-session creates its session, and tpm loads
    # resurrect after init runs, so wait for both.
    for _ in $(seq 1 50); do
        script="$(tmux -S "$socket" show-option -gqv @resurrect-restore-script-path)"
        [ -n "$script" ] && tmux -S "$socket" has-session 2>/dev/null && break
        script=""
        sleep 0.2
    done
    [ -n "$script" ] || exit 0

    # A server with more than one pane is in use, for example when this config
    # is first sourced into a running server. Restoring there would duplicate
    # every window.
    [ "$(pane_count "$socket")" -le 1 ] || exit 0
    tmux -S "$socket" run-shell "$script"
}

save_one() {
    local socket="$1" script dir start
    # Sockets outlive a crashed server.
    tmux -S "$socket" has-session 2>/dev/null || return 0
    # A blank server would replace the last good snapshot with an empty one.
    [ "$(pane_count "$socket")" -gt 1 ] || return 0
    script="$(tmux -S "$socket" show-option -gqv @resurrect-save-script-path)"
    [ -n "$script" ] || return 0
    dir="$(tmux -S "$socket" show-option -gqv @resurrect-dir)"
    mkdir -p "$dir"

    start=$(date +%s)
    # The hourly and sleep triggers can fire together, and two saves into one
    # folder at once corrupt the snapshot.
    if command -v lockf >/dev/null; then
        lockf -s -t 0 "$dir/.save.lock" tmux -S "$socket" run-shell "$script quiet" || {
            echo "$(date '+%F %T') $(basename "$socket"): save already running, skipped"
            return 0
        }
    else
        tmux -S "$socket" run-shell "$script quiet"
    fi
    echo "$(date '+%F %T') $(basename "$socket"): saved to $dir in $(( $(date +%s) - start ))s"
}

cmd_save_all() {
    local socket_dir socket
    socket_dir="${TMUX_TMPDIR:-/tmp}/tmux-$(id -u)"
    for socket in "$socket_dir"/*; do
        [ -S "$socket" ] || continue
        save_one "$socket" &
    done
    wait
}

case "${1:-}" in
    init) cmd_init ;;
    restore) cmd_restore "$2" ;;
    save-all) cmd_save_all ;;
    *) echo "usage: $(basename "$0") init|save-all" >&2; exit 1 ;;
esac

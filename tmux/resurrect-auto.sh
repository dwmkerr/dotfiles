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

# The Claude sessions file that belongs to the snapshot 'last' points at, so
# rolling 'last' back to an older snapshot also rolls back its sessions.
claude_file() {
    echo "$1/claude_$(basename "$(readlink "$1/last")" .txt).tsv"
}

# Resurrect drops an empty pane title when it reads its own file back, which
# shifts the columns and reopens that pane in the home folder.
fill_blank_titles() {
    local id title
    tmux -S "$1" list-panes -a -F '#{pane_id} #{pane_title}' | while read -r id title; do
        [ -n "$title" ] || tmux -S "$1" select-pane -t "$id" -T "$(hostname -s)"
    done
}

# Resurrect can relaunch a command but not the conversation it was in. The
# restored pane shows the old conversation, and this list gives the session id
# and folder to resume it by hand: cd <folder> && claude --resume <id>. Claude
# records the session each process is running in <config dir>/sessions/<pid>.json.
list_claude_sessions() {
    local target pane_pid pid launch file procs
    # Listing processes takes ~0.3s on a busy Mac, so do it once, not per pane.
    procs="$(ps -axo pid=,ppid=,args=)"
    tmux -S "$1" list-panes -a -F '#S:#I.#P #{pane_pid}' | while read -r target pane_pid; do
        # Name the launcher so a session is never resumed with more permissions
        # than it was started with.
        awk -v p="$pane_pid" '$2 == p && /claude/ {
            print $1, (/--dangerously-skip-permissions/ ? "yoloclaude" : "claude")
        }' <<< "$procs" | while read -r pid launch; do
            for file in "$HOME"/.claude*/sessions/"$pid".json; do
                [ -f "$file" ] || continue
                jq -r --arg t "$target" --arg l "$launch" '[$t, $l, .sessionId, .cwd] | @tsv' "$file"
            done
        done
    done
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
    local socket="$1" script dir start started
    # Sockets outlive a crashed server.
    tmux -S "$socket" has-session 2>/dev/null || return 0
    # A blank server would replace the last good snapshot with an empty one.
    [ "$(pane_count "$socket")" -gt 1 ] || return 0
    # A save during the startup restore would record a half-restored server.
    started="$(tmux -S "$socket" display-message -p '#{start_time}')"
    [ $(( $(date +%s) - started )) -ge "${RESURRECT_AUTO_MIN_AGE:-300}" ] || return 0
    script="$(tmux -S "$socket" show-option -gqv @resurrect-save-script-path)"
    [ -n "$script" ] || return 0
    dir="$(tmux -S "$socket" show-option -gqv @resurrect-dir)"
    mkdir -p "$dir"
    fill_blank_titles "$socket"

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
    list_claude_sessions "$socket" > "$dir/.claude.tmp" && mv "$dir/.claude.tmp" "$(claude_file "$dir")"
    find "$dir" -maxdepth 1 -name 'claude_*.tsv' -mtime +30 -delete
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

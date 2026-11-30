# Desktop

Wallpapers, rendered at 3456x2234 (MacBook Pro 16" native). Text is set in Hack.

- `shell-crosshair.png` - vim motions as a crosshair, with shell, tmux, vim edit/visual and coding agent (Claude Code) keys in the corners.
- `shell-terminal.png` - the same set as four tmux panes in a terminal window.
- `vim-shortcuts2560x1600.png`, `vim-black.png` - the original vim-only wallpapers.

tmux keys use `<leader>` for the prefix. The default is `C-b`; the pane/window bindings match `tmux/tmux.conf`.

Set on every desktop (macOS):

```bash
osascript -e "tell application \"System Events\"
  repeat with d in desktops
    set picture of d to \"$PWD/desktop/shell-crosshair.png\"
  end repeat
end tell"
```

The vim wallpaper is based on:

http://www.naleid.com/2010/10/04/vim-movement-shortcuts-wallpaper.html

Thanks!

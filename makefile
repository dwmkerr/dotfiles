default: help

.PHONY: help
help: # Show help for each of the Makefile recipes.
	@grep -E '^[a-zA-Z0-9 -]+:.*#'  Makefile | sort | while read -r l; do printf "\033[1;32m$$(echo $$l | cut -f 1 -d':')\033[00m:$$(echo $$l | cut -f 2- -d'#')\n"; done

.PHONY: link
link: # Creates symbolic links.
	ln -sfn ${PWD}/shell.sh ~/.shell.sh
	ln -sfn ${PWD}/shell.d ~/.shell.d
	ln -sfn ${PWD}/shell.functions.d ~/.shell.functions.d
	ln -sfn ${PWD}/shell.private.d ~/.shell.private.d
	# Identity files hold live GitHub tokens, so no other account on the machine
	# may read them.
	chmod 700 shell.private.d
	chmod 600 shell.private.d/*.identity 2>/dev/null || true
	mkdir -p ~/.local/bin
	ln -sfn ${PWD}/shell.functions.d/identity/asid ~/.local/bin/asid
	ln -sfn ${PWD}/vim/vimrc ~/.vimrc
	mkdir -p ~/.vim ~/.config/nvim
	ln -sfn ${PWD}/vim/coc-settings.json ~/.vim/coc-settings.json
	ln -sfn ${PWD}/vim/coc-settings.json ~/.config/nvim/coc-settings.json
	ln -sfn ${PWD}/tmux/tmux.conf ~/.tmux.conf
	mkdir -p ~/.tmux
	ln -sfn ${PWD}/tmux/resurrect-auto.sh ~/.tmux/resurrect-auto.sh
	ln -sfn ${PWD}/tmux/themes ~/.tmux/themes
	mkdir -p ~/.config/kitty && ln -sfn ${PWD}/terminal/kitty/kitty.conf ~/.config/kitty/kitty.conf
	ln -sfn ${PWD}/terminal/kitty/macos-launch-services-cmdline ~/.config/kitty/macos-launch-services-cmdline
	ln -sfn ${PWD}/terminal/kitty/sessions ~/.config/kitty/sessions
	ln -sfn ${PWD}/terminal/kitty/kitty-identity ~/.local/bin/kitty-identity
	mkdir -p ~/.config/ghostty && ln -sfn ${PWD}/terminal/ghostty/config ~/.config/ghostty/config && ln -sfn ${PWD}/terminal/ghostty/dwmkerr ~/.config/ghostty/dwmkerr && ln -sfn ${PWD}/terminal/ghostty/gaspode ~/.config/ghostty/gaspode
	ln -sfn ${PWD}/zsh/zshrc ~/.zshrc
	ln -sfn ${PWD}/zsh/zshenv ~/.zshenv
	ln -sfn ${PWD}/bash/bashrc ~/.bashrc
	ln -sfn ${PWD}/bash/bash_profile ~/.bash_profile
	ln -sfn ${PWD}/ag/ignore ~/.ignore
	mkdir -p ~/Library/Application\ Support/Code/User/ && ln -sfn ${PWD}/vscode/settings.json  ~/Library/Application\ Support/Code/User/settings.json || echo "error: can't link VSCode settings.json"
	mkdir -p ~/.claude
	ln -sfn ${PWD}/claude/CLAUDE.md ~/.claude/CLAUDE.md || echo "error: can't link CLAUDE.md"
	ln -sfn ${PWD}/claude/settings.json ~/.claude/settings.dotfiles.json || echo "error: can't link claude settings.dotfiles.json"
	ln -sfn ${PWD}/claude/statusline.sh ~/.claude/statusline.sh || echo "error: can't link claude statusline.sh"
	@if [ -d ~/.claude/hooks ] && [ ! -L ~/.claude/hooks ]; then echo "error: ~/.claude/hooks is a real directory, move it aside then re-run"; else ln -sfn ${PWD}/claude/hooks ~/.claude/hooks; fi
	mkdir -p ~/.config/opencode/plugin
	ln -sfn ${PWD}/opencode/plugin/tmux-notify.js ~/.config/opencode/plugin/tmux-notify.js || echo "error: can't link opencode tmux-notify.js"

.PHONY: tmux-autosave
# Saves every tmux server at :59 each hour, and before sleep when sleepwatcher
# is installed (brew install sleepwatcher).
tmux-autosave: # Install launchd agents that save tmux sessions.
	@mkdir -p ~/Library/LaunchAgents ~/Library/Logs
	@for name in hourly $$(command -v sleepwatcher >/dev/null && echo sleep); do \
		plist=~/Library/LaunchAgents/com.dwmkerr.tmux-resurrect-$$name.plist; \
		launchctl bootout gui/$$(id -u) "$$plist" 2>/dev/null || true; \
		sed -e "s|__SCRIPT__|${PWD}/tmux/resurrect-auto.sh|" -e "s|__HOME__|$$HOME|g" \
			-e "s|__SLEEPWATCHER__|$$(command -v sleepwatcher)|" \
			tmux/launchd/com.dwmkerr.tmux-resurrect-$$name.plist > "$$plist"; \
		launchctl bootstrap gui/$$(id -u) "$$plist" && echo "Loaded $$plist"; \
	done
	@command -v sleepwatcher >/dev/null || echo "sleepwatcher not installed: no save on sleep (brew install sleepwatcher, then re-run)"

.PHONY: iterm-profiles
# Profiles share nearly all their keys, so the common ones live in base.json and
# each overlay holds only what differs. A change to the keyboard map, colours or
# font is then made in one place. Overlays in ~/.shell.private.d/iterm2 are
# merged too, for identities that should not be named in this public repo.
iterm-profiles: # Install iTerm2 dynamic profiles.
	@mkdir -p ~/Library/Application\ Support/iTerm2/DynamicProfiles
	@jq -s '.[0] as $$base | {Profiles: [.[1:][] | $$base * .]}' \
		terminal/iTerm2/base.json terminal/iTerm2/profiles/*.json \
		$$(ls ~/.shell.private.d/iterm2/*.json 2>/dev/null) \
		> ~/Library/Application\ Support/iTerm2/DynamicProfiles/dotfiles.json
	@echo "Installed $$(jq '.Profiles | length' ~/Library/Application\ Support/iTerm2/DynamicProfiles/dotfiles.json) profiles"

.PHONY: private-files-backup
private-files-backup: # Backup private config files (ssh keys etc). Pass FILTER=<glob> to limit.
	./private-files/private-files-backup.sh "$(FILTER)"

.PHONY: private-files-restore
private-files-restore: # Restore private config files (ssh keys etc).
	./private-files/private-files-restore.sh

.PHONY: install-binaries
install-binaries: # Install dotfiles binaries to /usr/local/bin.
	./scripts/install-binaries.sh

.PHONY: setup
setup: # Setup the local machine.
	./setup.sh

.PHONY: test-shell.d
test-shell.d: # Test and time the shell configuration file.
	./scripts/test-shell.d.sh

# Perform MacOSX Dock Configuration.
if [[ "$os" != "osx" ]]; then
    echo "warning: cannot setup OSX configuration on '${os}', stopping..."
    return 0
fi

if ask "$os: Standardise Dock Configuration?" N; then
    # Set my preferred dock size and enable magnification.
    defaults write com.apple.dock tilesize -int 32
    defaults write com.apple.dock largesize -float 64
    defaults write com.apple.dock magnification -bool true

    # Only show apps which are open, rather than shortcuts.
    defaults write com.apple.dock static-only -bool true

    # Restart the dock.
    killall Dock
fi    

if ask "$os: Enable 'tap-to-click'?" N; then
    # https://www.compsmag.com/how-to/turning-on-mac-touch-to-click-support-from-command-line/
    defaults write com.apple.AppleMultitouchTrackpad Click -bool true
    sudo defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Click -bool true
    sudo defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
    sudo defaults write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
    echo "'tap-to-click' enabled - this will be applied on restart..."
    echo "WARNING: cannot automate tap to click setup"
    echo "         use 'Preferences > Trackpad' to set maually"
fi

# The value matches the System Settings slider, from 0 to 3. macOS only reads it
# at login, so it applies after logging out, or at once if the slider is moved.
if ask "$os: Set trackpad tracking speed to 1?" N; then
    defaults write -g com.apple.trackpad.scaling -float 1
fi

# Control Center reads these per-host keys, 18 is 'Always Show in Menu Bar'. By
# default sound only shows when active, and bluetooth does not show at all.
if ask "$os: Show Bluetooth and Sound in the menu bar?" N; then
    defaults -currentHost write com.apple.controlcenter Bluetooth -int 18
    defaults -currentHost write com.apple.controlcenter Sound -int 18
    killall ControlCenter
fi

if ask "$os: Set default view to 'List'?" N; then
    defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"; killall Finder
fi

if ask "$os: Set wallpaper?" N; then
    osascript -e "tell application \"Finder\" to set desktop picture to POSIX file \"$(pwd)/desktop/vim-shortcuts2560x1600.png\""
fi

if ask "$os: Show hidden files and folders?" N; then
    defaults write com.apple.finder AppleShowAllFiles -bool true; killall Finder
fi

if ask "$os: Show the path bar in Finder?" N; then
    defaults write com.apple.finder ShowPathbar -bool true; killall Finder
fi

if ask "$os: Setup 'reattach-to-user-namespace' to allow proper clipboard support in the shell?" N; then
    brew install reattach-to-user-namespace
fi

# Get the current computer name and ask if the user wants to change it.
computer_name=$(scutil --get ComputerName)
if ask "$os: Computer name is '${computer_name}', would you like to change it?" N; then
    printf "Enter the new computer name: "
    read new_computer_name
    scutil --set ComputerName "${new_computer_name}"
fi

# Get the current host name and ask if the user wants to change it.
host_name=$(scutil --get HostName)
if ask "$os: Host name is '${host_name}', would you like to change it?" N; then
    printf "Enter the new host name (no spaces): "
    read new_host_name
    scutil --set HostName "${new_host_name}"
fi

# Get the current local host name and ask if the user wants to change it.
local_host_name=$(scutil --get LocalHostName)
if ask "$os: Local Host name is '${local_host_name}', would you like to change it?" N; then
    printf "Enter the new local host name (no spaces): "
    read new_local_host_name
    scutil --set LocalHostName "${new_local_host_name}"
fi

# Bail if we are not on OSX.
if [[ "$os" != "osx" ]]; then
    echo "warning: cannot setup OSX applications on '${os}', stopping..."
    return 0
fi

# Note that I no longer install the following apps - they are installed by the
# enterprise profile:
# - slack

# Ask to install enterprise applications
if ask "$os: List applications that must be manually installed??" N; then
    echo "Slack"
    echo "Docker Desktop: https://docs.docker.com/desktop/setup/install/mac-install/"
fi

apps=('bitwarden'
    'cyberduck'
    'docker'
    'font-hack'
    # The stable Ice release crashes on macOS 26; the beta cask supports it.
    'jordanbaird-ice@beta' # menu bar manager, keeps icons clear of the notch
    'iterm2'
    'kitty'
    'joplin'
    'notion'
    'minikube'
    'parallels'
    'spectacle'
    'spotmenu'
    'spotify'
    'superwhisper'
    'tlrc' # tldr (via brew)
    'vagrant'
    'virtualbox'
    'visual-studio-code'
    'vlc'
)

for app in ${apps[@]}; do
    if ask "$os: Install tool '${app}'?" N; then
        brew install ${app}
    fi
done

# Zzz shows when the Mac will sleep and keeps it awake. Use the cask rather than
# a local build: only the signed release can run the lid-closed helper, so it
# never needs a password or a sudoers rule. Homebrew refuses casks from third
# party taps until the tap is trusted.
if ask "$os: Install Zzz (sleep menu bar app)?" N; then
    brew tap dwmkerr/tools
    brew trust dwmkerr/tools
    brew install --cask dwmkerr/tools/zzz
fi

# Install Linux apps.
apps=('coreutils'
    'findutils'
    'gawk'
    'gnu-indent'
    'gnu-sed'
    'gnu-tar'
    'gnutls'
    'grep'
    'telnet'
    'ossp-uuid' # uuid linux tool
    'tree'
    'wget'
)
for app in ${apps[@]}; do
    if ask "$os: Install tool '${app}'?" N; then
        brew install ${app}
    fi
done

#!/usr/bin/env bash
shopt -s nullglob
set -e
source "./tools/ask.sh"

# private-files-restore.sh
#
# This script is used to restore private and sensitive files, such as ssh keys and
# gpg keys, from an encrypted AWS S3 bucket.

echo "WARNING: aws/gpg/pinentry-mac must be installed and configured..."
echo "run 'make setup' first and install 'git + gpg' features"

# Load the helper functions and the configure_aws_profile function.
script_dir="$(dirname "$(readlink -f "$0")")"
source "${script_dir}/helper-functions.sh"
source "${script_dir}/../shell.functions.d/configure-aws-profile.sh"

# Set the bucket name and profile. This can be overwritten if needed.
profile=${DOTFILES_PRIVATE_PROFILE:-dwmkerr}
bucket=${DOTFILES_PRIVATE_S3_BUCKET:-dwmkerr-dotfiles-private}

# Ensure the AWS profile is configured and credentials work - noop if so.
configure_aws_profile "${profile}" || exit 1

# Alicloud CLI configuration and credentials.
restore_safe "s3://${bucket}/aliyun/config.json" "$HOME/.aliyun/" 

# AWS CLI configuration and credentials
restore_safe "s3://${bucket}/aws/config" "$HOME/.aws/"
restore_safe "s3://${bucket}/aws/credentials" "$HOME/.aws/"

# Azure CLI configuration and credentials.
restore_safe "s3://${bucket}/azure/config" "$HOME/.azure/"

# Google Cloud CLI configuration and credentials.
echo -n "Restore Google Cloud configuration and credentials? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    dest="$HOME/.config/gcloud/"
    mkdir -p "${dest}"
    aws s3 sync --profile "${profile}" "s3://${bucket}/config/gcloud" "${dest}"
fi

# Restore SSH keys and config.
echo -n "Restore SSH keys and configuration? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    dest="$HOME/.ssh/"
    mkdir -p "${dest}"
    aws s3 sync --profile "${profile}" "s3://${bucket}/ssh" "${dest}"

    # Folders are owned by curent user, private keys are 600, public keys are 644.
    chmod 700 ~/.ssh
    find ~/.ssh -type f -exec chmod 0600 {} \;
    find ~/.ssh/*.pub -type f -exec chmod 0644 {} \;
    find ~/.ssh -type d -exec chmod 0700 {} \;

fi

# Warn about authorizing secret keys for SSO.
echo "Warning: Any GitHub Organisations which require SSO will need to have"
echo "their authorisation set up for your SSH keys. Configure this at:"
echo "  https://github.com/settings/keys"
echo ""

# Restore GPG secret keys.
echo -n "Restore backup GPG keys? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    aws s3 cp --profile "${profile}" "s3://${bucket}/gpg/secret-keys.asc" - | gpg --import
fi

# Restore GPG trust database.
echo -n "Restore GPG trust database? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    aws s3 cp --profile "${profile}" "s3://${bucket}/gpg/trust-database.txt" - | gpg --import-ownertrust
fi

# Restore identity files (git/GitHub per-terminal identities).
echo -n "Restore identity files? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    dest="$HOME/.shell.private.d/"
    mkdir -p "${dest}"
    aws s3 sync --profile "${profile}" "s3://${bucket}/identities" "${dest}" --exclude "*" --include "*.identity"
    mkdir -p "${dest}iterm2"
    aws s3 sync --profile "${profile}" "s3://${bucket}/identities/iterm2" "${dest}iterm2" --exclude "*" --include "*.json"
fi

echo -n "Restore private shell config (OAuth tokens, work profiles)? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    dest="$HOME/.shell.private.d/"
    mkdir -p "${dest}"
    aws s3 sync --profile "${profile}" "s3://${bucket}/shell.private.d" "${dest}"
    # S3 keeps no file modes. Lock down files in subfolders too (service account
    # keys), and give scripts back the execute bit that kitty sessions need.
    find "${dest}" -type d -exec chmod 0700 {} \;
    find "${dest}" -type f -exec chmod 0600 {} \;
    find "${dest}" -type f -name "*.sh" -exec chmod 0700 {} \;
fi

# Restore Boxes config.
if ask "Restore '~/boxes.json'" N; then
    restore_safe "s3://${bucket}/boxes.json" ~/.boxes.json
fi

# Restore tool credentials and API keys, stored under home/ at their paths
# relative to the home folder.
echo -n "Restore tool credentials and API keys (App Store Connect, cloudflared, npm...)? (Warning, will overwrite existing) [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    aws s3 sync --profile "${profile}" "s3://${bucket}/home" "$HOME"
    aws s3 ls --profile "${profile}" --recursive "s3://${bucket}/home/" \
        | awk '{ sub(/^([^ ]+ +){3}home\//, ""); print }' \
        | while read -r rel; do chmod 0600 "$HOME/$rel"; done
fi

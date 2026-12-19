#!/usr/bin/env bash
shopt -s nullglob
set -e
source "./tools/ask.sh"

# private-files-backup.sh
#
# This script is used to copy private and sensitive files, such as ssh keys and
# gpg keys, to an encrypted AWS S3 bucket. These files can then be restored to
# another machine by running the 'restore-private-files.sh' script.

# Load the helper functions and the configure_aws_profile function.
script_dir="$(dirname "$(readlink -f "$0")")"
source "${script_dir}/helper-functions.sh"
source "${script_dir}/../shell.functions.d/configure-aws-profile.sh"

# Set the bucket name and profile. This can be overwritten if needed.
profile=${DOTFILES_PRIVATE_PROFILE:-dwmkerr}
bucket=${DOTFILES_PRIVATE_S3_BUCKET:-dwmkerr-dotfiles-private}

# Optional glob filter from first argument (e.g. "*.identity", "ssh/*").
filter_pattern="${1:-}"

# Ensure the AWS profile is configured and credentials work - noop if so.
configure_aws_profile "${profile}" || exit 1

echo ""
echo "Scanning for files to backup..."

# Arrays to track files
declare -a files_to_backup=()
declare -a files_missing=()
declare -a backup_commands=()
declare -A backup_file_map=()

# Function to check and queue file for backup
queue_for_backup() {
    local file="$1"
    local destination="$2"
    local flags="$3"

    # If a filter pattern was provided, skip files that don't match.
    if [[ -n "$filter_pattern" ]] && [[ "$file" != $filter_pattern ]]; then
        return
    fi

    if [ -r "$file" ]; then
        files_to_backup+=("$file -> $destination")
        backup_commands+=("aws s3 cp --profile \"${profile}\" \"$file\" \"$destination\" $flags")
        backup_file_map["$file"]="backed_up"
    else
        files_missing+=("$file")
        backup_file_map["$file"]="missing"
    fi
}

# Alicloud CLI configuration and credentials.
queue_for_backup ~/.aliyun/config.json "s3://${bucket}/aliyun/"

# AWS CLI configuration and credentials.
queue_for_backup ~/.aws/config "s3://${bucket}/aws/"
queue_for_backup ~/.aws/credentials "s3://${bucket}/aws/"

# Azure CLI configuration and credentials.
queue_for_backup ~/.azure/config "s3://${bucket}/azure/"

# boxes CLI configuration. Private because some box commands hold passwords.
queue_for_backup ~/.boxes.json "s3://${bucket}/boxes/"

# Google Cloud CLI configuration and credentials.
for path in ~/.config/gcloud/configurations/*; do
    [ -e "$path" ] || continue
    queue_for_backup "${path}" "s3://${bucket}/config/gcloud/configurations/"
done
queue_for_backup ~/.config/gcloud/credentials.db "s3://${bucket}/config/gcloud/"
queue_for_backup ~/.config/gcloud/application_default_credentials.json "s3://${bucket}/config/gcloud/"

# AI configuration files
queue_for_backup ~/.ai/config.yaml "s3://${bucket}/ai/"
queue_for_backup ~/.ai/config.openai.yaml "s3://${bucket}/ai/"
queue_for_backup ~/.ai/config.gemeni.yaml "s3://${bucket}/ai/"

# The shell and vim rc files are symlinks into this repo, so only the git
# config, which holds per-machine settings, needs a copy.
queue_for_backup ~/.gitconfig "s3://${bucket}/git/"

# Copy SSH keys and config. Symlinks are aliases for keys already copied.
for path in ~/.ssh/*; do
    [ -L "$path" ] && continue
    if [ -f "$path" ]; then
        queue_for_backup "${path}" "s3://${bucket}/ssh/"
    elif [ -d "$path" ]; then
        queue_for_backup "${path}" "s3://${bucket}/ssh/$(basename $path)/" "--recursive"
    fi
done

# Identity files (git/GitHub per-terminal identities).
for path in ~/.shell.private.d/*.identity; do
    [ -e "$path" ] || continue
    queue_for_backup "${path}" "s3://${bucket}/identities/"
done

# iTerm2 profiles for identities that should not be named in this public repo.
for path in ~/.shell.private.d/iterm2/*.json; do
    [ -e "$path" ] || continue
    queue_for_backup "${path}" "s3://${bucket}/identities/iterm2/"
done

# Private shell config that is not an identity: OAuth tokens, work profiles,
# and folders such as service account keys. iterm2 is handled above, and the
# glob skips dot folders such as .archived.
for path in ~/.shell.private.d/*; do
    case "$path" in *.identity|*/iterm2) continue ;; esac
    if [ -f "$path" ]; then
        queue_for_backup "${path}" "s3://${bucket}/shell.private.d/"
    elif [ -d "$path" ]; then
        queue_for_backup "${path}" "s3://${bucket}/shell.private.d/$(basename "$path")/" "--recursive"
    fi
done

# Boxes config
queue_for_backup ~/.boxes.json "s3://${bucket}/"

# Tool credentials and API keys that cannot be recreated from this repo. Each
# path is relative to the home folder and is stored under home/ at the same
# path, so the restore script can sync home/ straight back into ~.
home_paths=(
    .appstoreconnect                            # App Store Connect API keys (.p8 downloads once) and signing certs
    .cloudflared                                # Cloudflare tunnel cert and credentials
    .boto                                       # Google Cloud Storage
    .npmrc                                      # npm registry token
    .mc/config.json                             # MinIO client
    .terraform.d/credentials.tfrc.json          # Terraform Cloud token
    .litellm-config.yaml                        # LiteLLM provider keys
    .gitconfig-dwmkerr-agent                    # git identity for the agent account
    .config/ai-gateway                          # AI gateway env
    .config/dwmkerr/ga4-service-account.json    # Google Analytics service account
    .config/neonctl/credentials.json            # Neon CLI
    .config/gcloud-sylvi                        # second gcloud config for Sylvi
    .pi/agent/auth.json                         # pi agent
    .dorabot/gateway-token                      # dorabot gateway
)
for rel in "${home_paths[@]}"; do
    path="$HOME/$rel"
    if [ -d "$path" ]; then
        # gcloud logs run to tens of MB and hold nothing worth restoring.
        queue_for_backup "${path}" "s3://${bucket}/home/${rel}/" "--recursive --exclude 'logs/*'"
    else
        queue_for_backup "${path}" "s3://${bucket}/home/${rel}"
    fi
done

echo ""
echo "=== HOME DIRECTORY ANALYSIS ==="
echo ""
echo "Legend:"
echo "  ✓ = Will be backed up"
echo "  ✗ = Not in backup list"
echo "  ? = In backup list but file missing"
echo ""

# Get all files and directories in home directory (excluding subdirectories)
while IFS= read -r -d '' file; do
    filename=$(basename "$file")
    
    # Skip . and .. entries
    if [[ "$filename" == "." || "$filename" == ".." ]]; then
        continue
    fi
    
    # Check backup status
    if [[ -n "${backup_file_map["$file"]}" ]]; then
        if [[ "${backup_file_map["$file"]}" == "backed_up" ]]; then
            echo "  ✓ $filename"
        elif [[ "${backup_file_map["$file"]}" == "missing" ]]; then
            echo "  ? $filename (missing)"
        fi
    else
        echo "  ✗ $filename"
    fi
done < <(find ~/ -maxdepth 1 -print0 | sort -z)

echo ""
echo "=== BACKUP PREVIEW ==="
echo ""
echo "Files that WILL be backed up (${#files_to_backup[@]} files):"
for file in "${files_to_backup[@]}"; do
    echo "  ✓ $file"
done

echo ""
echo "Files that will be SKIPPED (missing) (${#files_missing[@]} files):"
for file in "${files_missing[@]}"; do
    echo "  ? $file"
done

echo ""
echo "=== SUMMARY ==="
echo "Total files to backup: ${#files_to_backup[@]}"
echo "Total files missing: ${#files_missing[@]}"
echo ""

# Single confirmation for all file backups
if [ ${#files_to_backup[@]} -gt 0 ]; then
    echo -n "Proceed with backup of all ${#files_to_backup[@]} files? [y/n]: "
    read confirm
    
    if [[ $confirm =~ ^[Yy] ]]; then
        echo ""
        echo "Starting backup..."
        
        # Execute all backup commands
        backup_count=0
        for i in "${!backup_commands[@]}"; do
            backup_count=$((backup_count + 1))
            echo "[$backup_count/${#backup_commands[@]}] ${files_to_backup[$i]}"
            eval "${backup_commands[$i]}" || echo "  ⚠ skipped (non-regular file or error)"
        done
        
        echo ""
        echo "✓ File backups completed successfully!"
    else
        echo "File backup cancelled."
    fi
else
    echo "No files found to backup."
fi

# Handle GPG keys separately (they require special handling)
echo ""
echo "=== GPG BACKUP ==="
echo -n "Export and backup GPG secret keys? [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    echo "Backing up GPG secret keys..."
    gpg --export-secret-keys --armor | aws s3 cp --profile "${profile}" - "s3://${bucket}/gpg/secret-keys.asc"
    echo "✓ GPG secret keys backed up"
fi

echo -n "Export and backup GPG trust database? [y/n]: "
read yesno
if [[ $yesno =~ ^[Yy] ]]; then
    echo "Backing up GPG trust database..."
    gpg --export-ownertrust | aws s3 cp --profile "${profile}" - "s3://${bucket}/gpg/trust-database.txt"
    echo "✓ GPG trust database backed up"
fi

echo ""
echo "=== INSTRUCTIONS FOR ADDING MORE FILES ==="
echo ""
echo "To add more files to the backup list, edit this script and add lines like:"
echo "  queue_for_backup ~/.filename \"s3://\${bucket}/path/\""
echo ""
echo "Common files you might want to add:"
echo "  queue_for_backup ~/.vimrc \"s3://\${bucket}/vim/\""
echo "  queue_for_backup ~/.zshrc \"s3://\${bucket}/shell/\""
echo "  queue_for_backup ~/.bashrc \"s3://\${bucket}/shell/\""
echo "  queue_for_backup ~/.gitconfig \"s3://\${bucket}/git/\""
echo "  queue_for_backup ~/.npmrc \"s3://\${bucket}/npm/\""
echo ""

echo "=== BACKUP COMPLETE ==="
echo "All backup operations finished!"

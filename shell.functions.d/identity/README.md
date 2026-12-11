# Identities

Per-terminal git/GitHub identities.

## How it works

Each identity is a small shell file that sets env vars (`GIT_AUTHOR_NAME`, `GIT_AUTHOR_EMAIL`, `GH_TOKEN`, etc.) for the current shell. Git and `gh` respect these automatically.

## File layout

```
shell.functions.d/identity/
  identity.sh                # shell function (sourced via shell.sh)
  identity-colors.sh         # badge colour map, shared with the statusline
  asid                       # run one command as an identity
  README.md

~/.shell.private.d/
  myname.identity            # identity config (secrets — never committed)
  project-2.identity
```

Identity `.identity` files live in `~/.shell.private.d/`, not in this directory. They contain secrets (GitHub tokens) and are never committed to git. They are backed up via `make private-files-backup`.

## Creating an identity

Copy an existing `.identity` file and fill in the fields:

```bash
cp ~/.shell.private.d/dwmkerr.identity ~/.shell.private.d/myname.identity
```

Fields:

| Field | Description |
|-------|-------------|
| `IDENTITY_NAME` | Short name used in commands and prompt |
| `IDENTITY_GIT_NAME` | Git author/committer name |
| `IDENTITY_GIT_EMAIL` | Git author/committer email |
| `IDENTITY_GIT_SIGNING_KEY` | GPG fingerprint, or path to an SSH public key (optional) |
| `IDENTITY_GIT_SIGNING_FORMAT` | `openpgp` (default) or `ssh` |
| `IDENTITY_GH_TOKEN` | GitHub personal access token for `gh` CLI |
| `IDENTITY_GH_LOGIN` | Expected GitHub login, asserted by `identity check` |
| `IDENTITY_GIT_SSH_KEY` | Private key used for git over SSH (`GIT_SSH_COMMAND`, agent bypassed) |
| `IDENTITY_AWS_PROFILE` | AWS CLI profile exported as `AWS_PROFILE` while the identity is loaded (optional) |
| `IDENTITY_CLAUDE_CONFIG_DIR` | Claude Code config directory exported as `CLAUDE_CONFIG_DIR`, giving the identity its own Claude login, settings, MCP servers and plugins (optional) |
| `IDENTITY_COLOR` | Badge colour: black, red, green, yellow, blue, magenta (or pink), cyan, white (or grey). Anything else falls back to white |
| `IDENTITY_ICON` | Emoji shown in `identity list` output |
| `IDENTITY_HIDE_PS1` | Set to `1` to hide the PS1 badge for this identity |

## Signing

Git has no environment variable for the signing key, so the loader injects
`user.signingkey`, `gpg.format` and `commit.gpgsign` through `GIT_CONFIG_COUNT`.

An identity with no `IDENTITY_GIT_SIGNING_KEY` gets signing switched **off** and
its inherited signing key blanked. Without that, the global `commit.gpgsign`
signs every identity's commits with whatever key `~/.gitconfig` names.

SSH signing needs the public key listed in `~/.ssh/allowed_signers` for git to
verify its own signatures, and registered on GitHub as a Signing key (separate
from an Authentication key) for GitHub to show them as Verified.

## Usage

`identity.sh` is sourced automatically via `shell.sh`. Commands:

```bash
identity list       # show available identities
identity myname     # load the 'myname' identity
identity            # show current identity
identity status     # show identity, git, and GitHub auth details
identity check      # verify the token is live and owned by the expected account
identity clear      # unset identity, revert to global gitconfig
```

## Running one command as an identity

`identity` is a shell function, so it exists only in interactive shells. Agents,
hooks, scripts and anything running `zsh -c` have no identity at all, and git and
gh quietly fall back to the global gitconfig and the gh keyring. `asid` closes
that gap - it is a standalone script, so it works from any context:

```bash
asid gaspode git push          # run one command as that identity
asid gaspode                   # show what the identity resolves to
asid -c gaspode                # verify its token with GitHub
asid -l                        # list identities
```

It loads the identity in its own process, so nothing leaks into the calling
shell, and it refuses to run at all if the identity has no token - rather than
silently running as whoever the keyring holds.

## Claude Code accounts

Claude Code reads its login and configuration from `CLAUDE_CONFIG_DIR` (default `~/.claude`) when it starts. An identity with `IDENTITY_CLAUDE_CONFIG_DIR` set runs `claude` against that directory, so it can use a different Claude account, in parallel with sessions in other terminals. Log in once with `claude` after loading the identity. The directory needs its own `CLAUDE.md`, `settings.json`, MCP servers and plugins; nothing is inherited from `~/.claude`.

## Prompt badge

The PS1 theme shows a colored identity badge on the prompt line. If `identity.sh` isn't sourced, the badge is silently skipped.


## Access control

Which repos an identity may push to is GitHub's job, not this tool's - an
identity can push where its account has write access and nowhere else, enforced
server side. There was a `pre-push` hook here that blocked pushes by repo name;
it was removed because it duplicated that check badly, and local hooks are
skippable with `--no-verify` in any case.

GitHub does not check *who authored* a commit, only who pushed it. Signed
commits are what makes a mismatch visible.

## iTerm2 profiles

Each identity can have an iTerm2 profile in `terminal/iTerm2/`. Profiles run `identity <name> && tmux -L <socket> new-session -A -s <session>` as initial text, giving fully isolated tmux sessions per identity.

## kitty sessions

`kitty-identity <name>` opens a kitty window from `<name>.session`, found in
`~/.shell.private.d/kitty/` first, then `terminal/kitty/sessions/`. The session
sets `DOTFILES_IDENTITY` and colours on that window only, with `launch --env`
and `--color`, and starts the identity's tmux server. All windows share one
kitty instance, so cmd+backtick switches between them. Identities that should
not be named publicly keep their session in `~/.shell.private.d/kitty/`, which
`make private-files-backup` copies to S3.

## Future ideas

- `identity init` command to scaffold new identities interactively

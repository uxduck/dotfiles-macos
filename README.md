# dotfiles-macos

Reproducible set up for my macOS machines. Using a bare git repo (files are not inside the cloned folder), we set the working tree to be the home folder instead. Then we install tools using nix, nix-darwin, brew and mas commands. Consider forking the repo and modifying the files to customize your setup.

## Usage

### Setting up a new machine

- Open Terminal.app and run

```bash
xcode-select --install
```

- Click "Install" and wait for it to finish
- Run

```bash
echo "Clone the repo into ~/.cfg"
git clone --bare https://github.com/uxduck/dotfiles-macos.git $HOME/.cfg
dotfiles() {
    /usr/bin/git --git-dir=$HOME/.cfg --work-tree=$HOME "$@"
}
echo "Hide untracked files"
dotfiles config --local status.showUntrackedFiles no
echo "Getting files"
dotfiles checkout
dotfiles remote set-url origin git@github.com:uxduck/dotfiles-macos.git
dotfiles update-index --assume-unchanged .gitconfig
# Install rosetta
softwareupdate --install-rosetta --agree-to-license

# Install Homebrew (it is managed outside Nix). https://brew.sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install Nix with Determinate Systems. https://docs.determinate.systems/
curl -fsSL https://install.determinate.systems/nix | sh -s -- install --determinate

# First time setup, run (taken from https://github.com/nix-darwin/nix-darwin)
# For a non-development machine, add NIX_DARWIN_PROFILE=lite after `sudo` (see "Lite profile" below).
sudo NIX_DARWIN_HOST="$(scutil --get LocalHostName)" NIX_DARWIN_USER="$(whoami)" nix run nix-darwin/nix-darwin-25.05#darwin-rebuild -- switch --flake ~/.config/dotfiles --impure
```

- If you get errors (like `files would be overwritten by checkout`), see <https://www.atlassian.com/git/tutorials/dotfiles>
- Applying further changes: `nix-rebuild` (it remembers the profile the machine was built with)
- Optional:
  - Run setup app for initial provisioning (SSH keys, TPM, etc.): `NIX_DARWIN_USER="$(whoami)" nix run ~/.config/dotfiles#setup --impure` (add `NIX_DARWIN_PROFILE=lite` to skip TPM, mise and Rust)
  - to clear all dock icons, run `nix run ~/.config/dotfiles#reset-dock-icons`
- For signed commits, [set up GPG](#set-up-gpg) with the existing signing subkey.

### Lite profile (non-development machines)

Set `NIX_DARWIN_PROFILE=lite` on the first `darwin-rebuild` to get the same macOS defaults, zsh + Starship prompt, git/GPG config, fonts and Tailscale boot daemon, and a smaller set of command-line tools.

- Apps (Homebrew casks, installed with `brew` directly since Homebrew is managed outside Nix): Google Chrome, Obsidian, PDF Expert, Calibre, ChatGPT, Claude, VLC, Rectangle, Tailscale, iTerm2, Maple Mono fonts (`font-maple-mono`, `-nf`, `-nf-cn`), plus AeroSpace, Bitwarden, CleanShot and Slack on the lite Mac
- Nix provides vim, fzf, zoxide, GnuPG, LazyGit, gh, trash, tree, wget and htop. Install FFmpeg with `brew install ffmpeg` for `optimize`.
- Lite skips tmux, Neovim, direnv, VS Code associations and automatic toolchain installation. Both profiles use existing mise shims. To install just the pinned Node version with mise, run `mise install node@25`.

Apps that were installed by hand can be handed over to Homebrew (so `brew upgrade` manages them) with `brew install --cask --adopt <cask>`.

### Making changes

`dotfiles` and its short alias `dtf` both run Git against this dotfiles repository.

- Make changes to any config
- Run `dlg` for these dotfiles or `lg` for the current repository. Both profiles include LazyGit.
- Add the file to the git staging area: run `dotfiles add $filename`
- Commit: run `dotfiles commit -m "example commit message"`
- push to github: run `dotfiles push`
- [on other machines] pull changes: `dotfiles pull`
- Any other git commands? Use `dotfiles` instead of git

### Updating the nix flake

- Run `nix flake update`
  - This helps update the flake inputs, which will pull the latest versions of the Homebrew taps
- Then rebuild as normal: `nix-rebuild`

For more details on Nix configuration, environment variables, manually managed configs (NeoVim, Tmux), and GPG key sync and Pinentry, see [`~/.config/dotfiles/README.md`](.config/dotfiles/README.md).

## Limitations

- Can't rebuild without internet...
- Git UIs/tools usually use the current directory for the repo. Because we use bare repo, this is harder. For example, this is not supported by Fork: https://github.com/fork-dev/Tracker/issues/247. lazygit does with `lazygit --git-dir=$HOME/.cfg --work-tree=$HOME` as per https://github.com/jesseduffield/lazygit/discussions/1201
- Unfortunately, this doesn’t currently automate all macOS settings or app configuration (and licenses/activation). Some people have used chezmoi, but my first attempt caused some issues.

## Project history

- Inspired by <https://www.atlassian.com/git/tutorials/dotfiles>
- Inspired by <https://gist.githubusercontent.com/eknowles/71ed8b770cd66adb96d5fbe8241e01e8/raw/532392d60d4973421e29b040a2867c224eb5f0c8/mac-setup.md>

## Set up GPG

My trusted Macs use the same passphrase-protected GPG signing subkey. The primary
and encryption private keys stay on the YubiKey. I can sign commits with the
YubiKey unplugged. The signing fingerprint is the same on each Mac.

- **Verify signatures or refresh an existing Mac.** [Sync the public certificate](.config/dotfiles/README.md#sync-the-public-certificate).
- **Sign on a new Mac.** Sync the public certificate, then [copy the existing signing subkey once](.config/dotfiles/README.md#copy-the-signing-subkey-once).
  Skip the private transfer if the subkey is already present.

The signing subkey has no expiry. A new Mac doesn't need a new GPG identity,
a per-machine subkey or an annual renewal. If a copy is compromised, revoke the
subkey using the primary key on a trusted machine, distribute the updated
certificate and replace the subkey on every Mac that held it.

### Configure Git

The checked-in [Git config](.gitconfig) selects the signing subkey and enables
commit and tag signing. Check the effective settings inside the repo first.
Importing a GPG key leaves any existing SSH signing setup in place.

```bash
git config --show-origin --get-regexp '^(gpg\.format|gpg\.program|user\.signingkey|commit\.gpgsign|tag\.gpgsign)$'
```

To switch a Mac to this setup, use the following settings. The trailing `!`
selects the exact signing subkey. SSH authentication for pushing and pulling
is independent of commit signing.

```bash
git config --global gpg.format openpgp
git config --global gpg.program /run/current-system/sw/bin/gpg
git config --global user.signingkey '0x0541CB6FA5A1DD15!'
git config --global commit.gpgsign true
git config --global tag.gpgsign true
```

After the next signed commit, run `git verify-commit HEAD` and
`git log -1 --format='%GF'`. The signing fingerprint should match
`7E602BB3B9908F6740E7D1240541CB6FA5A1DD15`.

### Register the public certificate

When the certificate changes, refresh its public copy in
[GitHub's SSH and GPG key settings](https://github.com/settings/keys) and on
any other Git hosts that verify the key. Adding a Mac with the same subkey
doesn't change the certificate. Copy only this public export to the clipboard.

```bash
gpg --armor --export 6A4BE50A13CE50C14E3187955FC80BAF2B00A4F9 | pbcopy
```

### Creating a separate identity

Use `gpg --full-generate-key` only to create a new identity. If you fork these
dotfiles, substitute your own fingerprints in the examples and Git config.
Keep an encrypted offline backup and a revocation certificate somewhere safe.
The signing subkey on a Mac cannot restore the primary key.

# Nix

## Environment variables

- `NIX_DARWIN_HOST` (required): The hostname for the darwin configuration (e.g., `$(scutil --get LocalHostName)`). Do not use `hostname -s` — macOS mDNS deduplication can silently change the kernel hostname (e.g. `batmark` → `batmark-4`) when multiple network interfaces are active, but `scutil --get LocalHostName` always returns the configured name.
- `NIX_DARWIN_USER` (required): The username for the configuration (e.g., `$(whoami)`)

## NeoVim

NeoVim config (`~/.config/nvim`) is managed manually (AstroNvim), not through nix. Do not add nix modules that write to `~/.config/nvim` — they will overwrite your config on every `darwin-rebuild switch`.

## Starship (Zsh prompt)

Starship is enabled via `programs.starship.enable = true` in `home.nix`, which handles both installation and zsh integration.

To customize, edit `~/.config/starship.toml`. Currently using the `gruvbox-rainbow` preset:

```bash
starship preset gruvbox-rainbow -o ~/.config/starship.toml
```

Browse other presets with `starship preset --list`.

Full configuration reference: https://starship.rs/config/

## Tmux

Tmux config (`~/.tmux.conf`) is managed manually with TPM, not through home-manager's `programs.tmux`. Using `programs.tmux` requires a full Nix rebuild on every config change, which is too slow for iterating on tmux settings. These files are still version-controlled via the bare git repo (`dotfiles` alias).

For overall setup instructions, see the [root README](../../README.md).

### iTerm2: Right Option as Meta

The tmux config uses `M-[` / `M-]` (Alt+brackets) for switching windows. To use both Option keys for these bindings in iTerm2:

1. Set **both** Option keys to Esc+: Settings > Profiles > Keys > General > Left Option key = Esc+, Right Option key = Esc+
2. Re-add `#` (lost on UK keyboards where `#` = Option+3): Settings > Profiles > Keys > Key Mappings > **+** > Keyboard shortcut: Option+3, Action: Send Text, Value: `#`

## Shell startup

Home Manager generates `~/.zshenv`, `~/.zprofile`, and `~/.zshrc`. Edit `programs.zsh.profileExtra` in `home.nix` for login-shell integrations such as Homebrew and OrbStack. The first activation preserves an existing plain `~/.zprofile` as `~/.zprofile.before-home-manager`; the generated symlink and backup are not tracked in Git.

## Shell functions

Custom zsh functions live in `programs.zsh.initContent` in `home.nix`. They take effect after a `nix-rebuild`.

### `optimize` — compress video for sharing

Run `brew install ffmpeg` once. `optimize` uses software HEVC (`libx265`) with the `fast` preset in both modes. Large, high-frame-rate recordings can still take longer than playback. Switching to `slow` spends more CPU time on compression and may save space.

```bash
optimize --help
optimize demo.mov             # demo.opt.mp4 at the original resolution
optimize --small clip.mov     # clip.opt.mp4 within 1280×720
optimize *.mp4 clip.mkv       # batch
```

| Mode | Video | Stereo AAC | Best for |
| --- | --- | --- | --- |
| Default | Original resolution, CRF 16 | 192 kb/s | Screen recordings with fine text |
| `--small` | Fits inside 1280×720, CRF 22 | 128 kb/s | Smaller uploads where some detail loss is acceptable |

Both modes preserve aspect ratio, avoid upscaling and round dimensions down to even pixels for `yuv420p`. Files use the `hvc1` tag for Apple playback and `+faststart` for streaming. Check that your destination accepts HEVC.

Both modes write `<name>.opt.mp4` beside the source. The command skips existing outputs and inputs ending in `.opt.mp4`, reports the size change and reveals completed files in Finder. An already compressed file can grow. To try the other mode, move the first output aside and run the command on the original.

## Gotchas

> **Warning:** This setup is not guaranteed to succeed end-to-end. It depends on online services (Homebrew, Mac App Store, Nix caches, GitHub) that can fail at any time. If a single step fails, the entire rebuild can abort partway through, leaving the system in a partially-configured state. There is no automatic rollback — you have to fix the failing step and re-run.

- **Broken shell after failed rebuild (delayed, not immediate):** If a rebuild fails partway (e.g. a Homebrew cask fails, a flake attribute isn't found), home-manager activation never runs. Your symlinks (e.g. `~/.zshrc`) still point to old nix store paths. Everything works fine — until nix garbage collection eventually deletes those old paths, and your shell breaks. This can be days or weeks after the failed rebuild, making it very hard to connect cause and effect. **Always re-run a rebuild to completion after any failure**, even if you don't care about the change you were making.
- Mac App Store installs via `mas` are particularly unreliable on nix-darwin (frequent `MASError 5`). These are currently disabled in `flake.nix`.
- Homebrew itself is intentionally installed outside Nix. nix-darwin only manages the Brewfile-style package lists. Do not re-add `nix-homebrew`: Homebrew developer commands such as `brew style` expect a mutable Homebrew checkout and can fail when the Homebrew Ruby bundle lives in the read-only Nix store.

## Bad internet / flights

A full `darwin-rebuild switch` is not viable on bad internet — if any single step fails, the whole rebuild aborts. If you just need to install one thing, bypass nix and use Homebrew directly:

```bash
brew install <formula>
brew install --cask <cask>
```

This won't be managed by nix, but it works on spotty connections since you can just retry the one command that failed. Add it to `flake.nix` later when you're back on stable internet.

## Homebrew ownership

This setup expects the normal Homebrew installation at `/opt/homebrew` on Apple Silicon. If `type -a brew` shows `/usr/local/bin/brew` before `/opt/homebrew/bin/brew`, the stale nix-managed Homebrew shim is taking precedence and current Homebrew formulae may fail to load. Until the shell config is rebuilt, run Homebrew explicitly as `/opt/homebrew/bin/brew`.

If `brew config` reports a `HOMEBREW_REPOSITORY` ending in `.homebrew-is-managed-by-nix`, or `brew style` fails trying to write under `/nix/store`, the old nix-homebrew-managed installation is still active. Remove that managed prefix after confirming anything important is backed up, then reinstall Homebrew with the official installer and re-run `nix-rebuild`.

## GPG keys

The [root README](../../README.md#set-up-gpg) covers Git settings and public
key registration. These steps use the existing OpenPGP identity.

### GnuPG on macOS

Both profiles prefer Nix GnuPG and LazyGit in zsh. Git uses `/run/current-system/sw/bin/gpg`. Homebrew may still need its own GnuPG for `gpgme`. Check `brew uses --installed gnupg` before removing it.

Both installations share the agent socket in `~/.gnupg`. When switching providers, run the following once in a fresh shell. This clears cached passphrases.

```bash
/run/current-system/sw/bin/gpgconf --kill gpg-agent
/run/current-system/sw/bin/gpgconf --launch gpg-agent
gpg --version
gpg-connect-agent 'GETINFO version' /bye
```

### Check Pinentry

Nix installs GnuPG with a macOS Pinentry app. Let GnuPG locate its bundled
app. The old `pinentry-program /run/current-system/sw/bin/pinentry-mac`
override pointed at a missing executable and caused `No pinentry`.

After pulling changes to [gpg-agent.conf](../../.gnupg/gpg-agent.conf),
reload the agent from your normal macOS account. This clears cached
passphrases. The final command checks the app without asking for a PIN.

```bash
gpgconf --check-options gpg-agent
gpgconf --reload gpg-agent
pinentry_program="$(gpgconf --list-components | awk -F: '$1 == "pinentry" {print $3}')"
printf 'GETINFO version\nBYE\n' | "$pinentry_program"
```

### Sync the public certificate

For a new Mac, finish the Nix setup and sign in to its desktop first. On a
trusted source Mac, set the destination to the new Mac's SSH address. Remote
Login must be available on the destination. Verify the SSH host key against
the destination Mac and check the hostname before sending any keys.

```bash
new_mac='your-user@your-new-mac.local'
ssh -T "$new_mac" 'hostname && /run/current-system/sw/bin/gpg --version'
```

From that same shell, send the public certificate. Repeat this step after
changes to the certificate, such as an expiry update or revocation.

```bash
gpg --armor --export 6A4BE50A13CE50C14E3187955FC80BAF2B00A4F9 |
  ssh -T "$new_mac" '/run/current-system/sw/bin/gpg --import'
```

On the receiving Mac, check the full primary and signing fingerprints against
a trusted record. The signing subkey ending in `0541CB6FA5A1DD15` has no
expiry. Older expired subkeys can remain in the listing. Ownertrust is local
to each Mac and doesn't need to change for an import.

```bash
gpg --list-keys --keyid-format long --with-subkey-fingerprint --list-options show-unusable-subkeys 5FC80BAF2B00A4F9
gpg --list-secret-keys --keyid-format long --with-subkey-fingerprint
```

Stop here for verification only. For signing, skip the transfer below if
`0541CB6FA5A1DD15` already appears as plain `ssb`. A `#` means the secret key
is unavailable locally. A `>` indicates a smartcard.

### Copy the signing subkey once

Only do this for a trusted Mac that needs to sign. On the source Mac, use the
same verified SSH destination. The [exact subkey selector](https://www.gnupg.org/documentation/manuals/gnupg/Specify-a-User-ID.html)
ends in a quoted `!`. Keep it in place so the export includes only the
intended private signing subkey. The pipe sends it over SSH without writing
a private key file.

```bash
gpg --armor --export-secret-subkeys '7E602BB3B9908F6740E7D1240541CB6FA5A1DD15!' |
  ssh -T "$new_mac" '/run/current-system/sw/bin/gpg --import'
```

Enter the subkey passphrase only in the GPG prompts. Check both desktops for
Pinentry. Leave the YubiKey unplugged and test on the receiving Mac.

```bash
gpg --list-secret-keys --keyid-format long --with-subkey-fingerprint
printf 'Signing test\n' | gpg --local-user '0x0541CB6FA5A1DD15!' --clearsign | gpg --verify
```

Look for plain `ssb` beside the signing subkey and `Good signature` from the
test. Then [check Git's signing configuration](../../README.md#configure-git).

## LocalHostName, hostname and ComputerName

```bash
scutil --get ComputerName
scutil --get LocalHostName
hostname -s
```

To set all hostnames to a specific value:

```bash
NAME="EXAMPLE_MACHINE_NAME"
sudo scutil --set ComputerName "$NAME"
sudo scutil --set LocalHostName "$NAME"
sudo scutil --set HostName "$NAME"
```

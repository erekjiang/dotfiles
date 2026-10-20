# dotfiles

My macOS terminal setup: Ghostty + JetBrains Mono + Starship, plus gh, Codex CLI and Node.js.
Works on Intel and Apple silicon. No Homebrew or sudo needed: tools are installed from their
official releases into `~/.local`, with checksums verified where the project publishes them.

## What's inside

| Path | Linked to | What |
|---|---|---|
| `ghostty/config` | `~/.config/ghostty/config` | Ghostty: GitHub Light High Contrast, JetBrains Mono 15, quick terminal on `cmd+`` ` |
| `ghostty/themes/` | `~/.config/ghostty/themes/` | Theme snapshot |
| `starship/starship.toml` | `~/.config/starship.toml` | Pure-style single-line prompt: dir, git branch, dirty marker, commit; right side duration and time |
| `zsh/.zshrc` | `~/.zshrc` | `~/.local/bin` on PATH, Starship init |
| `install.sh` | | Installs tools and links the files above |

`install.sh` installs, if missing: `gh`, `starship`, `codex`, Node.js LTS (`node`/`npm`/`npx`),
and the JetBrains Mono font. Ghostty itself comes from https://ghostty.org/download
(or Homebrew if present).

## Set up a new Mac

```bash
git clone https://github.com/erekjiang/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

On a fresh Mac `git` prompts to install the Command Line Tools first. To skip that:

```bash
mkdir -p ~/dotfiles && curl -fsSL https://github.com/erekjiang/dotfiles/archive/refs/heads/master.tar.gz \
  | tar -xz --strip-components=1 -C ~/dotfiles && ~/dotfiles/install.sh
```

Existing config files are moved to `<file>.bak.<timestamp>` before being replaced with symlinks.
Configs are symlinked, so editing them in place edits this repo; commit and push to sync.

`./install.sh --link` only re-links configs without installing anything.

## Manual steps

- Ghostty: `cmd+shift+,` reloads config
- System Settings → Privacy & Security → Accessibility → enable Ghostty (for the `cmd+`` ` quick terminal)
- `gh auth login`, then run `codex` to sign in

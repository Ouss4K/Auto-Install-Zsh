# Zsh Installer

An interactive Bash script that installs Zsh with [Oh My Zsh](https://ohmyz.sh/) on Debian and Ubuntu, sets it up for KDE Konsole, and can undo the setup.

## Features

- Choose what to enable before anything is installed
- Pick a theme from a menu
- Optional CachyOS-style preset: Powerlevel10k, fzf, history search and `apt` aliases
- Optionally make Zsh the default in Konsole
- Back up your existing `.zshrc`
- Uninstall mode, with optional full removal of Zsh

## Requirements

- Debian or Ubuntu (uses `apt`)
- A user account with `sudo` rights
- An internet connection
- Konsole (only for the Konsole default option)

## Installation

```bash
git clone https://github.com/Ouss4K/Auto-Install-Zsh.git
cd Auto-Install-Zsh
bash install-zsh.sh
```

Do **not** run the script with `sudo`. It asks for your password when needed.

## Options

| Option | Description |
| --- | --- |
| Command suggestions | Suggests commands from your history (`zsh-autosuggestions`) |
| Syntax highlighting | Colors commands as you type |
| Live autocomplete | Shows a completion menu (`zsh-autocomplete`) |
| Git plugin | Adds Git aliases |
| Sudo plugin | Press `Esc` twice to add `sudo` |
| Konsole default | Sets Zsh as your login shell and Konsole profile |

## CachyOS-style preset

Inspired by [cachyos-zsh-config](https://github.com/CachyOS/cachyos-zsh-config) and adapted for Debian and Ubuntu. It installs Powerlevel10k, fzf, autosuggestions, syntax highlighting, history substring search and command-not-found. Run `p10k configure` to change the prompt.

## Themes

The menu offers `robbyrussell`, `amuse`, `agnoster`, `bira`, `af-magic`, `ys`, `bureau`, `candy`, `jonathan`, `random`, no theme, or any other theme name. See the [theme previews](https://github.com/ohmyzsh/ohmyzsh/wiki/Themes).

`agnoster` needs a Powerline font. The script installs `fonts-powerline`, but you may need to select the font in your terminal settings.

To change the theme later, edit `ZSH_THEME` in `~/.zshrc`, then run `exec zsh`.

## Uninstall

```bash
bash install-zsh.sh uninstall
```

This restores your previous shell, Konsole profile and `.zshrc`, as far as the script has a record or backup of them.

> **Warning:** answering `y` to "Delete Zsh completely?" permanently deletes the Zsh packages, `~/.oh-my-zsh`, `.zshrc`, `.zshenv` and your Zsh history.

The last step runs `sudo apt remove zsh` if Zsh is still installed. `apt` asks for confirmation first.

## Troubleshooting

**Zsh was not removed because an account still uses it.** Let the script switch that account to Bash, or do it yourself:

sudo apt remove zsh

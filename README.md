# Zsh Installer

An interactive Bash script that installs Zsh with [Oh My Zsh](https://ohmyz.sh/) on Debian and Ubuntu, sets it up for KDE Konsole, and can undo the setup.

## Features

- Choose what to enable before anything is installed
- Pick a theme from a menu
- Optionally make Zsh the default in Konsole
- Back up your existing `.zshrc`
- Uninstall mode, with optional full removal of Zsh

## Requirements

- Debian or Ubuntu (uses `apt`)
- A user account with `sudo` rights
- An internet connection
- Konsole (only for the Konsole default option)

## Installation

Replace `USERNAME/REPO` with this repository's path:

```bash
git clone https://github.com/USERNAME/REPO.git
cd REPO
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

```bash
sudo chsh -s /bin/bash root
```

**Konsole still opens the old shell.** Close all Konsole windows and reopen it. If needed, check **Settings → Manage Profiles**, or log out and back in.

## Disclaimer

This script changes your shell configuration and installs packages. Read it before running it, and try it in a virtual machine first.

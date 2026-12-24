#!/usr/bin/env bash

set -euo pipefail

echo "======================================"
echo "            Zsh Installer"
echo "======================================"

if ! command -v apt >/dev/null 2>&1; then
    echo "This script requires Debian or Ubuntu."
    exit 1
fi

if [ -n "${SUDO_USER:-}" ]; then
    echo "Run this script without sudo. It asks for your password when needed."
    exit 1
fi

# Yes/no question, default is yes
ask() {
    local answer
    while true; do
        read -rp "$1 [Y/n]: " answer
        case "${answer,,}" in
            ""|y|yes) return 0 ;;
            n|no)     return 1 ;;
            *)        echo "Please answer y or n." ;;
        esac
    done
}

# Write key=value inside a [group] of a KDE config file
set_key() {
    local file="$1" group="$2" key="$3" value="$4" tmp
    mkdir -p "$(dirname "$file")"
    touch "$file"
    tmp="$(mktemp)"
    awk -v g="[$group]" -v k="$key" -v v="$value" '
        /^\[/ { if (in_g && !done) { print k "=" v; done=1 }; in_g = ($0 == g) }
        in_g && index($0, k "=") == 1 { if (!done) print k "=" v; done=1; next }
        { print }
        END { if (!done) { if (!in_g) print g; print k "=" v } }
    ' "$file" > "$tmp"
    cat "$tmp" > "$file"
    rm -f "$tmp"
}

STATE="$HOME/.local/state/zsh-installer"
KONSOLERC="${XDG_CONFIG_HOME:-$HOME/.config}/konsolerc"
PROFILES="${XDG_DATA_HOME:-$HOME/.local/share}/konsole"

login_shell() { getent passwd "$(id -un)" | cut -d: -f7; }

konsole_default() {
    [ -f "$KONSOLERC" ] && sed -n 's/^DefaultProfile=//p' "$KONSOLERC" | head -n 1 || true
}

# Remember the original setup (only on the first run)
save_original() {
    [ -f "$STATE/saved" ] && return 0
    mkdir -p "$STATE"
    local old shell profile
    # A backup from an earlier run is closer to the original than the current file
    old="$(ls -1 "$HOME"/.zshrc.backup* 2>/dev/null | sort | head -n 1 || true)"
    shell="$(login_shell)"
    if [ -n "$old" ]; then
        cp "$old" "$STATE/zshrc"
        case "$shell" in */zsh) shell=/bin/bash ;; esac
    elif [ -f "$HOME/.zshrc" ]; then
        cp "$HOME/.zshrc" "$STATE/zshrc"
    fi
    echo "$shell" > "$STATE/shell"
    profile="$(konsole_default)"
    [ "$profile" = Zsh.profile ] && profile=""
    echo "$profile" > "$STATE/konsole"
    [ -d "$HOME/.oh-my-zsh" ] || touch "$STATE/new-ohmyzsh"
    touch "$STATE/saved"
}

# Move accounts still using Zsh (for example root) back to Bash
release_zsh() {
    local users user
    users="$(getent passwd | awk -F: '$7 ~ /\/zsh$/ { print $1 }')"
    [ -z "$users" ] && return 0
    echo "These accounts still use Zsh as login shell:" $users
    ask "Switch them to /bin/bash?" || return 1
    for user in $users; do
        sudo chsh -s /bin/bash "$user" || return 1
    done
}

uninstall() {
    local old
    old="$(ls -1 "$HOME"/.zshrc.backup* 2>/dev/null | sort | head -n 1 || true)"
    if [ ! -f "$STATE/saved" ] && [ -z "$old" ] && [ ! -f "$PROFILES/Zsh.profile" ] \
       && ! command -v zsh >/dev/null 2>&1; then
        echo "Nothing to uninstall."
        return 0
    fi

    echo
    if ! ask "Go back to your original terminal?"; then
        echo "Cancelled. Nothing was changed."
        return 0
    fi

    # Login shell
    local shell=/bin/bash previous="" packages=()
    [ -f "$STATE/shell" ] && shell="$(cat "$STATE/shell")"
    if [ "$(login_shell)" != "$shell" ]; then
        echo "Restoring login shell: $shell"
        chsh -s "$shell" || echo "Could not change it. Run: chsh -s $shell"
    fi

    # Konsole
    [ -f "$STATE/konsole" ] && previous="$(cat "$STATE/konsole")"
    if [ "$(konsole_default)" = Zsh.profile ]; then
        if [ -n "$previous" ]; then
            set_key "$KONSOLERC" "Desktop Entry" DefaultProfile "$previous"
        else
            sed -i '/^DefaultProfile=Zsh.profile$/d' "$KONSOLERC"
        fi
    fi
    rm -f "$PROFILES/Zsh.profile"

    # Zsh config (the current one is kept as .zshrc.removed)
    local original="$old"
    [ -f "$STATE/saved" ] && original="$STATE/zshrc"
    if [ -f "$HOME/.zshrc" ] && { [ -f "$STATE/saved" ] || grep -q oh-my-zsh "$HOME/.zshrc"; }; then
        mv "$HOME/.zshrc" "$HOME/.zshrc.removed"
    fi
    if [ -f "$original" ]; then cp "$original" "$HOME/.zshrc"; fi
    # Set old backups aside so a later uninstall does not reuse them
    for old in "$HOME"/.zshrc.backup*; do
        if [ -f "$old" ]; then mv "$old" "${old/.zshrc.backup/.zshrc.old}"; fi
    done
    [ -f "$STATE/new-zshenv" ] && sed -i '/^skip_global_compinit=1$/d' "$HOME/.zshenv"

    # Oh My Zsh
    if [ -d "$HOME/.oh-my-zsh" ] && { [ -f "$STATE/new-ohmyzsh" ] || [ ! -f "$STATE/saved" ]; }; then
        if ask "Delete Oh My Zsh (including your custom themes and plugins)?"; then
            rm -rf "$HOME/.oh-my-zsh"
        fi
    fi

    # Full removal of Zsh (default is no)
    local answer="" pkg
    echo
    echo "Full removal deletes the Zsh packages, Oh My Zsh, .zshrc, .zshenv and Zsh history."
    read -rp "Delete Zsh completely? [y/N]: " answer
    if [[ "${answer,,}" =~ ^(y|yes)$ ]]; then
        if ! release_zsh; then
            echo "Zsh was not removed."
        else
            packages=()
            for pkg in zsh zsh-common zsh-autosuggestions zsh-syntax-highlighting; do
                if dpkg -s "$pkg" >/dev/null 2>&1; then packages+=("$pkg"); fi
            done
            # apt shows the list and asks before removing
            if [ "${#packages[@]}" -eq 0 ] || sudo apt purge "${packages[@]}"; then
                rm -rf "$HOME/.oh-my-zsh" "$HOME/.zshrc" "$HOME/.zshrc.removed" \
                       "$HOME/.zshenv" "$HOME/.zsh_history" "$HOME"/.zcompdump* \
                       "$HOME/.p10k.zsh"
                echo "Zsh removed."
            else
                echo "Package removal cancelled, your Zsh files were kept."
            fi
        fi
    fi

    rm -rf "$STATE"

    # Final step: remove the Zsh package (apt asks before removing)
    if dpkg -s zsh >/dev/null 2>&1; then
        echo
        if release_zsh; then
            echo "Final step: sudo apt remove zsh"
            sudo apt remove zsh || echo "Zsh was not removed."
        else
            echo "Zsh was not removed."
        fi
    fi

    echo
    echo "Done! Close all Konsole windows, then open it again."
}

# ---------- Install or uninstall ----------
MODE="${1:-}"
if [ -z "$MODE" ]; then
    echo
    echo "1) Install"
    echo "2) Uninstall (back to the original terminal)"
    read -rp "Choose [1/2]: " MODE
fi
case "$MODE" in
    1|install)   ;;
    2|uninstall) uninstall; exit 0 ;;
    *)           echo "Usage: bash $0 [install|uninstall]"; exit 1 ;;
esac

# ---------- Choices (nothing is installed yet) ----------
echo
CACHY=no
AUTOCOMPLETE=no
if ask "Use the CachyOS-style setup (Powerlevel10k, fzf, history search)?"; then
    CACHY=yes
    AUTOSUGGEST=yes; HIGHLIGHT=yes; GIT=yes; SUDOPLUGIN=yes
    THEME=powerlevel10k/powerlevel10k
else
echo "Choose what to enable:"
AUTOSUGGEST=no; HIGHLIGHT=no; AUTOCOMPLETE=no; GIT=no; SUDOPLUGIN=no

if ask "Command suggestions (zsh-autosuggestions)?"; then AUTOSUGGEST=yes; fi
if ask "Syntax highlighting?";                       then HIGHLIGHT=yes; fi
if ask "Live autocomplete menu (zsh-autocomplete)?"; then AUTOCOMPLETE=yes; fi
if ask "Git aliases plugin?";                        then GIT=yes; fi
if ask "Sudo plugin (press Esc twice to add sudo)?"; then SUDOPLUGIN=yes; fi

echo
echo "Choose a theme (previews: https://github.com/ohmyzsh/ohmyzsh/wiki/Themes)"
THEMES=(robbyrussell amuse agnoster bira af-magic ys bureau candy jonathan random "no theme" "type another name")
PS3="Theme number: "
select THEME in "${THEMES[@]}"; do
    case "$THEME" in
        "") echo "Invalid number, try again." ;;
        "no theme") THEME=""; break ;;
        "type another name") read -rp "Theme name: " THEME; break ;;
        *) break ;;
    esac
done

echo
fi

echo "Theme:            ${THEME:-none}"
echo "Suggestions:      $AUTOSUGGEST"
echo "Highlighting:     $HIGHLIGHT"
echo "Autocomplete:     $AUTOCOMPLETE"
echo "Git plugin:       $GIT"
echo "Sudo plugin:      $SUDOPLUGIN"
echo
if ! ask "Start installation?"; then
    echo "Cancelled. Nothing was changed."
    exit 0
fi

# ---------- Installation ----------
echo "[1/4] Installing packages..."
PACKAGES=(zsh git curl)
[ "$AUTOSUGGEST" = yes ] && PACKAGES+=(zsh-autosuggestions)
[ "$HIGHLIGHT" = yes ] && PACKAGES+=(zsh-syntax-highlighting)
[ "$THEME" = agnoster ] && PACKAGES+=(fonts-powerline)
save_original
for pkg in "${PACKAGES[@]}"; do
    case "$pkg" in git|curl) continue ;; esac
    if ! dpkg -s "$pkg" >/dev/null 2>&1; then
        echo "$pkg" >> "$STATE/new-packages"
    fi
done
[ "$CACHY" = yes ] && PACKAGES+=(fzf command-not-found fonts-powerline)
sudo apt update
sudo apt install -y "${PACKAGES[@]}"
if [ -f "$STATE/new-packages" ]; then
    cat "$STATE/new-packages" >> "$STATE/packages"
    rm "$STATE/new-packages"
fi

echo "[2/4] Installing Oh My Zsh..."
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    installer="$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$installer"
fi
CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

if [ "$CACHY" = yes ]; then
    if [ ! -d "$CUSTOM/themes/powerlevel10k" ]; then
        git clone --depth 1 https://github.com/romkatv/powerlevel10k.git "$CUSTOM/themes/powerlevel10k"
    fi
    sudo apt update   # builds the command-not-found database

    # Apply the prompt style automatically (no setup wizard)
    if [ -f "$HOME/.p10k.zsh" ]; then
        cp "$HOME/.p10k.zsh" "$HOME/.p10k.zsh.backup.$(date +%Y%m%d-%H%M%S)"
    fi
    cp "$CUSTOM/themes/powerlevel10k/config/p10k-rainbow.zsh" "$HOME/.p10k.zsh"

    # Font for the prompt icons
    FONTS="$HOME/.local/share/fonts"
    mkdir -p "$FONTS"
    for style in Regular Bold Italic "Bold Italic"; do
        font="MesloLGS NF $style.ttf"
        if [ ! -f "$FONTS/$font" ]; then
            curl -fsSL -o "$FONTS/$font" \
                "https://github.com/romkatv/powerlevel10k-media/raw/master/${font// /%20}" \
                || echo "Could not download $font"
        fi
    done
    if command -v fc-cache >/dev/null 2>&1; then fc-cache -f "$FONTS"; fi
fi

if [ "$CACHY" = no ] && [ -n "$THEME" ] && [ "$THEME" != random ] \
   && [ ! -f "$HOME/.oh-my-zsh/themes/$THEME.zsh-theme" ] \
   && [ ! -f "$CUSTOM/themes/$THEME.zsh-theme" ]; then
    echo "Theme '$THEME' not found, using robbyrussell."
    THEME=robbyrussell
fi

PLUGINS=()
[ "$GIT" = yes ] && PLUGINS+=(git)
[ "$SUDOPLUGIN" = yes ] && PLUGINS+=(sudo)
if [ "$AUTOCOMPLETE" = yes ]; then
    PLUGINS+=(zsh-autocomplete)
    if [ ! -d "$CUSTOM/plugins/zsh-autocomplete" ]; then
        git clone --depth 1 https://github.com/marlonrichert/zsh-autocomplete.git \
            "$CUSTOM/plugins/zsh-autocomplete"
    fi
    # Ubuntu runs compinit globally, which conflicts with zsh-autocomplete
    if ! grep -qs '^skip_global_compinit=1' "$HOME/.zshenv"; then
        echo 'skip_global_compinit=1' >> "$HOME/.zshenv"
        touch "$STATE/new-zshenv"
    fi
fi

write_cachy_zshrc() {
    cat <<'ZSHRC'
# Instant prompt (keep at the top)
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
DISABLE_MAGIC_FUNCTIONS="true"      # faster, cleaner pasting
ENABLE_CORRECTION="true"
COMPLETION_WAITING_DOTS="true"
plugins=(git sudo fzf extract command-not-found)
source "$ZSH/oh-my-zsh.sh"

# History
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE SHARE_HISTORY

# Colored man page headings
export LESS_TERMCAP_md=$'\e[1;32m'
export LESS_TERMCAP_me=$'\e[0m'

# Aliases
alias c='clear'
alias update='sudo apt update && sudo apt full-upgrade'
alias cleanup='sudo apt autoremove --purge'
alias jctl='journalctl -p 3 -xb'
alias make='make -j$(nproc)'

# Suggestions, highlighting, then history search (order matters)
source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source "$ZSH/plugins/history-substring-search/history-substring-search.zsh"
bindkey '^[[A' history-substring-search-up
bindkey '^[[B' history-substring-search-down
bindkey '^[OA' history-substring-search-up
bindkey '^[OB' history-substring-search-down

# Run "p10k configure" to change the prompt
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
ZSHRC
}

echo "[3/4] Configuring Zsh..."
if [ -f "$HOME/.zshrc" ]; then
    BACKUP="$HOME/.zshrc.backup.$(date +%Y%m%d-%H%M%S)"
    cp "$HOME/.zshrc" "$BACKUP"
    echo "Old config saved to $BACKUP"
fi

if [ "$CACHY" = yes ]; then
    write_cachy_zshrc > "$HOME/.zshrc"
else
{
    echo 'export ZSH="$HOME/.oh-my-zsh"'
    echo "ZSH_THEME=\"$THEME\""
    echo "plugins=(${PLUGINS[*]})"
    echo 'source "$ZSH/oh-my-zsh.sh"'
    if [ "$AUTOSUGGEST" = yes ]; then
        echo "ZSH_AUTOSUGGEST_STRATEGY=(history)"
        echo "ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'"
        echo "source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
    fi
    # Syntax highlighting must stay last
    if [ "$HIGHLIGHT" = yes ]; then
        echo "source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
    fi
} > "$HOME/.zshrc"
fi

echo "[4/4] Installation complete."

# ---------- Final choice ----------
echo
if ask "Use Zsh by default when you open Konsole?"; then
    ZSH_PATH="$(command -v zsh)"

    # Default login shell
    if ! grep -Fxq "$ZSH_PATH" /etc/shells; then
        echo "$ZSH_PATH" | sudo tee -a /etc/shells >/dev/null
    fi
    chsh -s "$ZSH_PATH" || echo "Could not change the login shell, setting up Konsole only."

    # Konsole profile (keeps the colors and font of your current profile)
    mkdir -p "$PROFILES"

    CURRENT=""
    if [ -f "$KONSOLERC" ]; then
        CURRENT="$(sed -n 's/^DefaultProfile=//p' "$KONSOLERC" | head -n 1)"
    fi
    if [ -n "$CURRENT" ] && [ "$CURRENT" != Zsh.profile ] && [ -f "$PROFILES/$CURRENT" ]; then
        cp "$PROFILES/$CURRENT" "$PROFILES/Zsh.profile"
    fi

    set_key "$PROFILES/Zsh.profile" General Name Zsh
    set_key "$PROFILES/Zsh.profile" General Command "$ZSH_PATH"
    set_key "$PROFILES/Zsh.profile" General Parent FALLBACK/
    if [ "$CACHY" = yes ]; then
        set_key "$PROFILES/Zsh.profile" Appearance Font "MesloLGS NF,11,-1,5,50,0,0,0,0,0"
    fi
    set_key "$KONSOLERC" "Desktop Entry" DefaultProfile Zsh.profile

    echo "Done! Close all Konsole windows, then open Konsole again."
else
    echo "Default unchanged. Type 'zsh' to use it."
fi

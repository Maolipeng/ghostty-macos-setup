#!/bin/zsh
# macOS Ghostty setup. Run with /bin/zsh setup-ghostty-macos.sh.
emulate -L zsh
setopt errexit nounset pipefail
umask 077

usage() {
  cat <<'HELP'
用法  /bin/zsh setup-ghostty-macos.sh [--config-only] [--no-import]

安装并配置 Ghostty、Atuin、fzf、zoxide、Starship 和 Zsh 补全插件。
如果缺少 Homebrew，会启动官方安装程序，按 macOS 提示操作即可。
脚本只在 Ghostty 中加载新增的 Zsh 配置。Atuin 历史默认保存在本机。

  --config-only  使用已有的软件，只写配置
  --no-import    跳过导入旧的 Zsh 历史
  --help         显示此说明

Ctrl+R 搜索 Atuin，Ctrl+X 再按 Ctrl+R 搜索 fzf，选中后回车回填。
左 Option+C 找目录，Ctrl+T 插入路径，Tab 补全，右方向键接收灰字。
HELP
}

fail() {
  print -ru2 -- "$*"
  exit 1
}

config_only=0
import_history=1
for arg in "$@"; do
  case $arg in
    --config-only) config_only=1 ;;
    --no-import) import_history=0 ;;
    -h|--help) usage; exit 0 ;;
    *) fail "未知选项 $arg。运行 --help 查看用法。" ;;
  esac
done

[[ $(uname -s) == Darwin ]] || fail '此脚本适用于 macOS。'
(( EUID != 0 )) || fail '请用日常使用的 macOS 账户运行脚本。'

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/ghostty-setup"
mkdir -p -- "$state_dir"
touch "$state_dir/setup.lock"
zmodload zsh/system
zsystem flock -t 0 -f setup_lock "$state_dir/setup.lock" || fail '另一个 Ghostty 配置脚本正在运行。'

stage=$(mktemp -d "${TMPDIR:-/tmp}/ghostty-setup.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT

find_brew() {
  local candidate
  for candidate in "${commands[brew]:-}" /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -n $candidate && -x $candidate ]]; then
      print -r -- "$candidate"
      return
    fi
  done
  return 1
}

if ! brew_bin=$(find_brew); then
  (( ! config_only )) || fail '找不到 Homebrew。请去掉 --config-only 后重试。'
  print -r -- '正在启动 Homebrew 官方安装程序。'
  /usr/bin/curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$stage/homebrew-install.sh"
  /bin/bash "$stage/homebrew-install.sh"
  brew_bin=$(find_brew) || fail '安装后没有找到 Homebrew。'
fi
brew_prefix=$("$brew_bin" --prefix)
export PATH="$brew_prefix/bin:$brew_prefix/sbin:$PATH"

packages=(atuin fzf zoxide starship zsh-completions zsh-autosuggestions zsh-syntax-highlighting)
if (( ! config_only )); then
  installed=$("$brew_bin" list --formula)
  missing=()
  for formula in "${packages[@]}"; do
    if ! /usr/bin/grep -Fxq -- "$formula" <<< "$installed"; then
      missing+=("$formula")
    fi
  done
  if (( ${#missing[@]} )); then
    "$brew_bin" install --formula "${missing[@]}"
  fi
fi

atuin_bin="$brew_prefix/bin/atuin"
[[ -x $atuin_bin ]] || fail '找不到 Atuin。请去掉 --config-only 后重试。'
ghostty_bin=/Applications/Ghostty.app/Contents/MacOS/ghostty
if [[ ! -x $ghostty_bin ]]; then
  ghostty_bin="$HOME/Applications/Ghostty.app/Contents/MacOS/ghostty"
fi
if [[ ! -x $ghostty_bin ]]; then
  (( ! config_only )) || fail '找不到 Ghostty。请去掉 --config-only 后重试。'
  "$brew_bin" install --cask ghostty
  ghostty_bin=/Applications/Ghostty.app/Contents/MacOS/ghostty
  [[ -x $ghostty_bin ]] || fail '安装后没有在 /Applications 中找到 Ghostty。'
fi

zsh_dir=${ZDOTDIR:-$HOME}
if [[ -z ${ZDOTDIR:-} ]]; then
  zsh_dir=$(/bin/zsh -c 'print -rn -- "${ZDOTDIR:-$HOME}"')
fi
zshrc="$zsh_dir/.zshrc"
xdg_config=${XDG_CONFIG_HOME:-$HOME/.config}
mac_config="$HOME/Library/Application Support/com.mitchellh.ghostty"
ghostty_config="$mac_config/config.ghostty"
if [[ ! -e $ghostty_config && -f "$mac_config/config" ]]; then
  ghostty_config="$mac_config/config"
elif [[ ! -e $ghostty_config && -f "$xdg_config/ghostty/config.ghostty" ]]; then
  ghostty_config="$xdg_config/ghostty/config.ghostty"
elif [[ ! -e $ghostty_config && -f "$xdg_config/ghostty/config" ]]; then
  ghostty_config="$xdg_config/ghostty/config"
fi
atuin_config="${ATUIN_CONFIG_DIR:-${ATUIN_HOME:-$HOME/.atuin}}/config.toml"
if [[ -z ${ATUIN_CONFIG_DIR:-}${ATUIN_HOME:-} && ! -e $atuin_config && -f "$xdg_config/atuin/config.toml" ]]; then
  atuin_config="$xdg_config/atuin/config.toml"
fi

section_start='# >>> Ghostty terminal setup >>>'
section_end='# <<< Ghostty terminal setup <<<'
if [[ -e $zshrc ]]; then
  /usr/bin/awk -v start="$section_start" -v end="$section_end" '
    $0 == start { if (in_block || found++) exit 1; in_block = 1; next }
    $0 == end { if (!in_block) exit 1; in_block = 0; next }
    !in_block { print }
    END { if (in_block) exit 1 }
  ' "$zshrc" > "$stage/zshrc" || fail "现有配置中的 Ghostty 区块不完整，请检查 $zshrc"
else
  : > "$stage/zshrc"
fi

print -r -- "$section_start" >> "$stage/zshrc"
printf 'if [[ ${TERM_PROGRAM:-} == ghostty ]]; then\n  _ghostty_brew_prefix=%q\n' "$brew_prefix" >> "$stage/zshrc"
cat >> "$stage/zshrc" <<'ZSHRC'
  typeset -U path fpath
  path=("$_ghostty_brew_prefix/bin" "$_ghostty_brew_prefix/sbin" $path)
  fpath=("$_ghostty_brew_prefix/share/zsh-completions" "$_ghostty_brew_prefix/share/zsh/site-functions" $fpath)

  if [[ -z ${HISTFILE:-} ]]; then
    HISTFILE="$HOME/.zsh_history"
    HISTSIZE=100000
    SAVEHIST=100000
    setopt share_history hist_ignore_space hist_ignore_dups
  fi
  if (( ! $+functions[compdef] )); then
    autoload -Uz compinit
    compinit -d "${ZDOTDIR:-$HOME}/.zcompdump"
    zstyle ':completion:*' menu select
  fi

  if (( $+commands[zoxide] && ! $+functions[__zoxide_z] && ! $+aliases[z] )); then
    eval "$(zoxide init zsh)"
  fi
  if (( $+commands[fzf] && ! $+functions[fzf-history-widget] )); then
    : ${FZF_CTRL_R_OPTS:='--height=45% --layout=reverse --border --header="回车回填 · Esc 取消 · Ctrl-R 切换排序"'}
    source <(fzf --zsh)
  fi
  if [[ -n ${widgets[fzf-history-widget]-} ]]; then
    bindkey -M emacs '^X^R' fzf-history-widget
    bindkey -M viins '^X^R' fzf-history-widget
  fi
  if (( $+commands[atuin] && ! $+functions[_atuin_search] )); then
    eval "$(atuin init zsh)"
  fi
  if (( $+commands[starship] && ! $+functions[prompt_starship_precmd] )); then
    eval "$(starship init zsh)"
  fi

  _ghostty_autosuggestions="$_ghostty_brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  if [[ -r $_ghostty_autosuggestions && -z ${QTERM_SESSION_ID:-} ]] &&
     (( ! $+functions[_zsh_autosuggest_start] && ! $+functions[fig_precmd] )); then
    ZSH_AUTOSUGGEST_STRATEGY=(history completion)
    source "$_ghostty_autosuggestions"
  fi
  _ghostty_highlighting="$_ghostty_brew_prefix/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
  if [[ -r $_ghostty_highlighting ]] && (( ! $+functions[_zsh_highlight] )); then
    source "$_ghostty_highlighting"
  fi
  unset _ghostty_brew_prefix _ghostty_autosuggestions _ghostty_highlighting
fi
ZSHRC
print -r -- "$section_end" >> "$stage/zshrc"
/bin/zsh -n "$stage/zshrc"

# Ghostty's default bindings already include find, prompt navigation, split and palette.
if [[ -e $ghostty_config ]]; then
  /usr/bin/awk '!/^[[:space:]]*macos-option-as-alt[[:space:]]*=/' "$ghostty_config" > "$stage/ghostty"
else
  : > "$stage/ghostty"
fi
print -r -- 'macos-option-as-alt = left' >> "$stage/ghostty"
if ! "$ghostty_bin" +validate-config --config-file="$stage/ghostty"; then
  fail 'Ghostty 配置校验失败。现有文件未改动。'
fi

# Use Atuin's TOML editor to retain unrelated settings and comments.
if [[ -e $atuin_config ]]; then
  cp -p -- "$atuin_config" "$stage/config.toml"
else
  : > "$stage/config.toml"
fi
atuin_setting() {
  ATUIN_CONFIG_DIR="$stage" "$atuin_bin" config set "$1" "$2" >/dev/null
}
atuin_setting auto_sync false
atuin_setting update_check false
atuin_setting search_mode fuzzy
atuin_setting filter_mode global
atuin_setting workspaces true
atuin_setting inline_height 18
atuin_setting enter_accept false
atuin_setting bind_ctrl_r true
atuin_setting bind_up_arrow false
atuin_setting bind_ai_resume false
atuin_setting sync.mode off

backup_dir=''
install_config() {
  local source_file=$1 dest=$2 label=$3 temp_file
  # Resolve a symlink before replacing its target, so dotfile links stay intact.
  dest=${dest:A}
  if [[ -f $dest ]] && cmp -s -- "$source_file" "$dest"; then
    return
  fi
  mkdir -p -- "${dest:h}"
  if [[ -e $dest ]]; then
    [[ -f $dest ]] || fail "配置路径不是普通文件 $dest"
    if [[ -z $backup_dir ]]; then
      local backups="$state_dir/backups"
      mkdir -p -- "$backups"
      backup_dir=$(mktemp -d "$backups/$(date +%Y%m%d-%H%M%S).XXXXXXXX")
      print -r -- "原配置备份目录 $backup_dir"
    fi
    cp -p -- "$dest" "$backup_dir/$label"
  fi
  temp_file=$(mktemp "${dest}.ghostty-setup.XXXXXXXX")
  cat -- "$source_file" > "$temp_file"
  if [[ -f $dest ]]; then
    chmod "$(/usr/bin/stat -f %Lp "$dest")" "$temp_file"
  fi
  mv -f -- "$temp_file" "$dest"
}

install_config "$stage/config.toml" "$atuin_config" atuin-config.toml
install_config "$stage/ghostty" "$ghostty_config" ghostty-config
install_config "$stage/zshrc" "$zshrc" zshrc

history_file=${HISTFILE:-$HOME/.zsh_history}
import_stamp="${atuin_config:h}/.ghostty-zsh-history-imported"
if (( import_history )) && [[ -s $history_file && ! -e $import_stamp ]]; then
  print -r -- '正在将已有的 Zsh 历史导入本机 Atuin。'
  if HISTFILE="$history_file" "$atuin_bin" import zsh; then
    : > "$import_stamp"
  else
    fail '终端配置已完成，但历史导入失败。可以运行同一脚本重试。'
  fi
fi

print -r -- '配置完成。已打开的 Ghostty 可按 Command+Shift+, 重载，然后开一个新标签页。'

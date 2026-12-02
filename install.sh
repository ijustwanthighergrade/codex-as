#!/usr/bin/env bash
# Install codex-as by symlinking it from this repo (git pull = update).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="$HOME/.local/bin"; comp="${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions"
mkdir -p "$bin" "$comp"
ln -sfn "$here/codex-as" "$bin/codex-as"
ln -sfn "$here/completions/codex-as.bash" "$comp/codex-as"

# Pick a zsh completion directory. Prefer Homebrew's site-functions (already on
# zsh's fpath, zero config) when it exists and is writable; otherwise fall back
# to an XDG dir the user adds to fpath themselves.
zcomp=""
zsh_needs_fpath_hint=0
if command -v brew >/dev/null 2>&1; then
  brew_zdir="$(brew --prefix)/share/zsh/site-functions"
  if [ -d "$brew_zdir" ] && [ -w "$brew_zdir" ]; then
    zcomp="$brew_zdir"
  fi
fi
if [ -z "$zcomp" ]; then
  zcomp="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions"
  zsh_needs_fpath_hint=1
  mkdir -p "$zcomp"
fi
ln -sfn "$here/completions/_codex-as" "$zcomp/_codex-as"

echo "installed: $bin/codex-as, $comp/codex-as, $zcomp/_codex-as"
echo "open a new shell (or: source $comp/codex-as) for bash tab completion"
if [ "$zsh_needs_fpath_hint" -eq 1 ]; then
  echo "for zsh completion, if $zcomp is not already on your fpath, add these to ~/.zshrc:"
  echo "  fpath=($zcomp \$fpath)"
  echo "  autoload -Uz compinit && compinit"
else
  echo "open a new zsh shell for zsh tab completion"
fi

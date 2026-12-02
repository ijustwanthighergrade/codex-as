# bash completion for codex-as (account names come from ~/.codex-accounts)
_codex_as() {
  local cur="${COMP_WORDS[COMP_CWORD]}" first="${COMP_WORDS[1]}"
  local base="$HOME/.codex-accounts"
  local accounts non_default="" d n
  accounts=$(ls -1 "$base" 2>/dev/null)
  for d in "$base"/*; do
    [ -d "$d" ] && [ ! -L "$d" ] || continue
    n=$(basename "$d")
    non_default="$non_default $n"
  done
  if [ "$COMP_CWORD" -eq 1 ]; then
    COMPREPLY=($(compgen -W "list usage add rename default logout rm help $accounts" -- "$cur"))
    return
  fi
  case "$first" in
    usage|u)
      COMPREPLY=($(compgen -W "$accounts" -- "$cur")) ;;
    rename|mv)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "-y $non_default" -- "$cur"))
      elif [ "$COMP_CWORD" -eq 3 ] && [ "${COMP_WORDS[2]}" = "-y" ]; then
        COMPREPLY=($(compgen -W "$non_default" -- "$cur"))
      else
        COMPREPLY=()
      fi ;;
    logout)
      COMPREPLY=($(compgen -W "$non_default" -- "$cur")) ;;
    rm|remove)
      COMPREPLY=($(compgen -W "-y $non_default" -- "$cur")) ;;
    add|default|list|ls|help|-h|--help)
      COMPREPLY=() ;;
    *)
      COMPREPLY=($(compgen -W "resume exec review mcp -c --config -m --model -C --cd -p --profile -s --sandbox -a --ask-for-approval -i --image --help" -- "$cur")) ;;
  esac
}
complete -o default -F _codex_as codex-as

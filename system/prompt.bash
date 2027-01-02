# Carpetas en rosa al listar
export LS_COLORS="${LS_COLORS:-}:di=1;35"
alias ls="ls --color=auto"

# Prompt con una carita distinta cada vez; triste si el último comando ha fallado.
command -v starship >/dev/null || return 0
_caras_bien=('(•ᴗ•)' '(◕ᴗ◕)' '(>ᴗ<)' '(≧▽≦)' '(˶ᵔ ᵕ ᵔ˶)' '(ᵔᴗᵔ)')
_caras_mal=('(╥_╥)' '(T_T)' '(;ω;)' '(>_<)' '(╥ω╥)')
_carita() {
  if [[ ${STARSHIP_CMD_STATUS:-0} == 0 ]]; then
    export CARA_BIEN=${_caras_bien[RANDOM % ${#_caras_bien[@]}]}; unset CARA_MAL
  else
    export CARA_MAL=${_caras_mal[RANDOM % ${#_caras_mal[@]}]}; unset CARA_BIEN
  fi
}
# shellcheck disable=SC2034
starship_precmd_user_func=_carita
eval "$(starship init bash)"

# Shiroko greeting in new terminals (not the startup one, which shows fastfetch).
# Picks a random image from personaje/term/ (the rotation set), or term.png.
_pdir=~/.local/share/deck/personaje
if [[ $- == *i* && -z ${DECK_GREETED:-} && -n ${KITTY_WINDOW_ID:-} ]] && command -v kitten >/dev/null 2>&1; then
  _img=""
  if [[ -d $_pdir/term ]]; then
    _pics=("$_pdir"/term/*.png)
    [[ -e ${_pics[0]} ]] && _img=${_pics[RANDOM % ${#_pics[@]}]}
  fi
  [[ -z $_img && -f $_pdir/term.png ]] && _img=$_pdir/term.png
  if [[ -n $_img ]]; then
    kitten icat --align left "$_img" 2>/dev/null
    _g=('(=^･ω･^=)' '(≧▽≦)' '(｡•ᴗ•｡)' '(・ω・)ノ')
    printf '  \033[38;5;218m%s\033[0m\n\n' "${_g[RANDOM % ${#_g[@]}]}"
  fi
  unset _img _pics
fi
unset _pdir

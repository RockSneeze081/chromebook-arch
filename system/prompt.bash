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

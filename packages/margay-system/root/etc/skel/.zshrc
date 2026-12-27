# MargayOS - zsh

typeset -U path
path=("$HOME/.local/bin" $path)

# History
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS

setopt AUTO_CD INTERACTIVE_COMMENTS EXTENDED_GLOB
bindkey -e
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[3~' delete-char
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

# Completion
autoload -Uz compinit
[[ -d ${XDG_CACHE_HOME:-$HOME/.cache}/zsh ]] || mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
# full check once a day: opening a terminal stays fast
_dump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
if [[ -n $_dump(#qN.mh-24) ]]; then compinit -C -d "$_dump"; else compinit -d "$_dump"; touch "$_dump"; fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' list-colors ''

# Aliases
if (( $+commands[eza] )); then
    # only where a person is looking: without a terminal (coding agents, pipes) eza prints nothing or waits forever
    function ls { if [[ -t 0 && -t 1 ]]; then eza --group-directories-first "$@"; else command ls "$@"; fi }
    function ll { if [[ -t 0 && -t 1 ]]; then eza -lah --group-directories-first --git "$@"; else command ls -lah "$@"; fi }
else
    alias ls='ls --color=auto'
    alias ll='ls -lah'
fi
alias grep='grep --color=auto'

alias update=margay-update

export EDITOR=${EDITOR:-nano}
# fuzzy history (Ctrl+R), files (Ctrl+T), folders (Alt+C)
[[ -r /usr/share/fzf/key-bindings.zsh ]] && source /usr/share/fzf/key-bindings.zsh
[[ -r /usr/share/fzf/completion.zsh ]] && source /usr/share/fzf/completion.zsh

# Prompt
(( $+commands[starship] )) && eval "$(starship init zsh)"

# Plugins (syntax highlighting must be sourced last)
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#8A7A63'
[[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]] &&
    source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
[[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
    source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

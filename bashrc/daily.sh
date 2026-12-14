#!/bin/bash

########## Configurazione BASH ##########

# If not running interactively, don't do anything
case $- in
*i*) ;;
*) return ;;
esac

HISTSIZE=25000
HISTFILESIZE=25000

shopt -s histappend
shopt -s checkwinsize
# Alias definitions.
# You may want to put all your additions into a separate file like
# ~/.bash_aliases, instead of adding them here directly.
# See /usr/share/doc/bash-doc/examples in the bash-doc package.

if [ -f ~/.bash_aliases ]; then
  . ~/.bash_aliases
fi
# enable programmable completion features (you don't need to enable
# this, if it's already enabled in /etc/bash.bashrc and /etc/profile
# sources /etc/bash.bashrc).
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi

########## tmux ##########

# Verifica se la variabile di controllo è impostata e se non siamo già dentro una sessione tmux
# if [ -z "$TMUX" ]; then
# 	# Esegui il comando solo se la variabile non è impostata e non siamo già dentro una sessione tmux
# 	#!/bin/bash

# 	# Controlla se tmux ls ha un risultato
# 	if tmux ls 2>/dev/null; then
# 		# Se c'è una sessione esistente, collegati ad essa
# 		tmux a -t 0
# 	else
# 		# Se non ci sono sessioni, avviane una nuova
# 		tmux
# 	fi

# 	# Imposta la variabile di controllo
# fi

########## Alias ##########

# enable color support of ls and also add handy aliases
if [ -x /usr/bin/dircolors ]; then
  test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
  # non sovrascrivere un alias `ls` gia definito in ~/.bash_aliases (eza/exa)
  alias ls >/dev/null 2>&1 || alias ls='ls --color=auto'
  #alias dir='dir --color=auto'
  #alias vdir='vdir --color=auto'

  alias grep='grep --color=auto'
  alias fgrep='fgrep --color=auto'
  alias egrep='egrep --color=auto'
fi

########## programmi ##########

# Dracula theme for Bash
#export PS1="\[\033[38;5;204m\]\u\[$(tput sgr0)\]@\[$(tput bold)\]\[$(tput sgr0)\]\[\033[38;5;108m\]\h\[$(tput sgr0)\]:\[$(tput bold)\]\[$(tput sgr0)\]\[\033[38;5;216m\]\w\[$(tput sgr0)\]\[\033[38;5;37m\]\$ \[$(tput sgr0)\]"
# Funzione per il prompt di Git
#neofetch
#PS1='\[\e[38;5;124;1m\]\u\[\e[0m\] \[\e[38;5;65;1;2m\]\[\e[0m\] \[\e[38;5;215m\]\W\[\e[38;5;81;2m\]${PS1_CMD1}\[\e[0m\]'

#PROMPT_COMMAND='PS1_CMD1=$(git branch --show-current 2>/dev/null)'
#PS1='\[\e[38;5;124;1m\]\u\[\e[0m\] \[\e[38;5;64;1m\]\[\e[0m\] \[\e[38;5;215m\]\w\[\e[0m\] \[\e[38;5;75;2m\]${PS1_CMD1}\[\e[0m\] \[\e[38;5;70;2;3m\]\[\e[0m\] '
#sdkman
[[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && source "$HOME/.sdkman/bin/sdkman-init.sh"

# Load Angular CLI autocompletion.
source <(ng completion script 2>/dev/null)

# opencode
export PATH="$HOME/.opencode/bin:$PATH"
### bling.sh source start
test -f /usr/share/ublue-os/bling/bling.sh && source /usr/share/ublue-os/bling/bling.sh
### bling.sh source end
export PATH="$HOME/.local/bin:$PATH"

if [ -f "/home/linuxbrew/.linuxbrew/bin/brew" ]; then
	eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash)"
fi
if command -v zoxide >/dev/null 2>&1; then
	eval "$(zoxide init bash)"
fi

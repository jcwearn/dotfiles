# Sourced by ~/.zshrc. Like oh-my-zsh's update prompt, for the two yadm repos
# (dotfiles, and agent-config in ~/.claude).
#
# Startup only compares local refs with plain git (yadm itself is too slow to
# call on every shell), so there's no network on the critical path. origin/main
# is refreshed in the background at most once a day, over HTTPS (both repos are
# public), so the Bitwarden SSH agent is never asked. Declining an update
# silences it until origin/main moves again.
# Set YADM_UPDATE_DISABLE=1 (e.g. in ~/.zshrc.local) to turn it off.

_yadm_update_check_repo() {
  local name=$1 repo=$2
  local -a g=(git --git-dir="$repo")
  local cache=${XDG_CACHE_HOME:-$HOME/.cache}/yadm-update
  [[ -d $repo ]] || return 0

  local branch
  branch=$("${g[@]}" symbolic-ref -q --short HEAD)
  if [[ $branch != main ]]; then
    print -P "%F{yellow}[yadm]%f $name is on ${branch:-a detached HEAD}, not main"
    return 0
  fi

  local remote behind
  remote=$("${g[@]}" rev-parse -q --verify refs/remotes/origin/main) || return 0
  behind=$("${g[@]}" rev-list --count main..origin/main 2>/dev/null)
  (( behind > 0 )) || return 0
  [[ -r $cache/$name.declined && $(<"$cache/$name.declined") == "$remote" ]] && return 0

  if [[ -n $("${g[@]}" status --porcelain --untracked-files=no 2>/dev/null) ]]; then
    print -P "%F{yellow}[yadm]%f $name is $behind commit(s) behind origin/main but has local changes; pull by hand"
    return 0
  fi

  if read -q "?[yadm] $name is $behind commit(s) behind origin/main. Update now? [y/N] "; then
    print
    yadm --yadm-repo "$repo" pull --ff-only
  else
    print
    mkdir -p "$cache" && print -r -- "$remote" >"$cache/$name.declined"
  fi
}

_yadm_update_fetch() {
  local -a g=(git --git-dir="$1")
  local url
  url=$("${g[@]}" remote get-url origin 2>/dev/null) || return 0
  url=${url/#git@github.com:/https://github.com/}
  "${g[@]}" fetch -q "$url" +main:refs/remotes/origin/main
}

_yadm_update_check() {
  [[ -o interactive && -t 0 && -t 1 ]] || return 0
  [[ -n $CLAUDECODE || -n $YADM_UPDATE_DISABLE ]] && return 0
  command -v yadm >/dev/null || return 0

  local data=$HOME/.local/share/yadm
  _yadm_update_check_repo dotfiles "$data/repo.git"
  _yadm_update_check_repo agent-config "$data/agent-config.git"

  local cache=${XDG_CACHE_HOME:-$HOME/.cache}/yadm-update
  local -a fresh=("$cache"/last-fetch(N.mh-24))
  if (( ! ${#fresh} )); then
    mkdir -p "$cache" && touch "$cache/last-fetch"
    { _yadm_update_fetch "$data/repo.git"; _yadm_update_fetch "$data/agent-config.git"; } &>/dev/null &!
  fi
}

_yadm_update_check
unfunction _yadm_update_check

# sm - small sshfs wrapper for zsh on Linux. Source this file from ~/.zshrc
typeset -g SM_ROOT="${SM_ROOT:-$HOME/mnt}"

_sm_usage() {
  print -r -- "usage:
  sm [-i <key>] <host>[:path] [name]   mount (default: remote home, $SM_ROOT/<host>)
  sm ls                                list mounts
  sm cd <name>                         enter a mount
  sm umount [name]                     unmount one, or all"
}

# names of sshfs mounts directly under SM_ROOT
_sm_names() {
  local line t root=${SM_ROOT:A}
  findmnt -rn -t fuse.sshfs -o TARGET 2>/dev/null | while IFS= read -r line; do
    t=${(g::)line}
    [[ ${t:h} == $root ]] && print -r -- ${t:t}
  done
}

_sm_source() {
  local s
  s=$(findmnt -rn -t fuse.sshfs -o SOURCE --mountpoint "${SM_ROOT:A}/$1" 2>/dev/null)
  print -r -- ${(g::)s}
}

_sm_alive() { timeout 5 ls -A -- "$SM_ROOT/$1" >/dev/null 2>&1 }

_sm_valid() {
  [[ $1 =~ '^[A-Za-z0-9._@-]+$' && $1 != . && $1 != .. ]] && return 0
  print -u2 "sm: invalid name '$1' (use letters, digits . _ @ -)"
  return 1
}

_sm_mount() {
  local spec=$1 host remote name dir identity=$3
  local -a sshfs_args
  host=${spec%%:*}
  remote=
  [[ $spec == *:* ]] && remote=${spec#*:}
  name=${2:-${host#*@}}
  [[ -n $host ]] || { _sm_usage >&2; return 1 }
  _sm_valid "$name" || return 1
  (( $+commands[sshfs] )) || { print -u2 "sm: sshfs is not installed"; return 1 }
  if [[ -n $identity ]]; then
    if [[ ! -r $identity ]]; then
      print -u2 "sm: key '$identity' is not readable"
      return 1
    fi
    identity=${identity:A}
  fi
  dir=$SM_ROOT/$name

  if _sm_names | grep -qxF -- "$name"; then
    if ! _sm_alive "$name"; then
      print "sm: '$name' is not responding, remounting"
      fusermount3 -uz -- "$dir" || return 1
    elif [[ $(_sm_source "$name") == "$host:$remote" ]]; then
      print "sm: already mounted at $dir"
      return 0
    else
      print -u2 "sm: '$name' is used by $(_sm_source "$name"), pick another name"
      return 1
    fi
  fi

  mkdir -p -- "$dir" || return 1
  if [[ -n $(ls -A -- "$dir") ]]; then
    print -u2 "sm: $dir is not empty"
    return 1
  fi

  sshfs_args=(-o reconnect,ServerAliveInterval=15,ServerAliveCountMax=3,idmap=user)
  [[ -n $identity ]] && sshfs_args+=(-o "IdentityFile=$identity")
  if sshfs "$host:$remote" "$dir" "${sshfs_args[@]}"; then
    print "sm: mounted $host:$remote at $dir"
  else
    rmdir -- "$dir" 2>/dev/null
    print -u2 "sm: mount failed"
    return 1
  fi
}

_sm_umount_one() {
  local name=$1 dir=$SM_ROOT/$1
  [[ $PWD/ == $dir/* || $PWD/ == ${dir:A}/* ]] && builtin cd -- "$HOME"
  if ! fusermount3 -u -- "$dir" 2>/dev/null; then
    if _sm_alive "$name"; then
      print -u2 "sm: '$name' is busy, not unmounted"
      return 1
    fi
    fusermount3 -uz -- "$dir" || return 1
  fi
  rmdir -- "$dir" 2>/dev/null
  print "sm: unmounted $name"
}

sm() {
  emulate -L zsh
  local name rc=0 identity=
  if [[ $1 == -i ]]; then
    if [[ -z $2 ]]; then
      _sm_usage >&2
      return 1
    fi
    identity=$2
    shift 2
  fi
  case $1 in
    ''|-h|--help) _sm_usage ;;
    ls)
      for name in ${(f)"$(_sm_names)"}; do
        printf '%-20s %s\n' "$name" "$(_sm_source "$name")"
      done ;;
    cd|umount)
      if [[ $1 == umount && $# -eq 1 ]]; then
        for name in ${(f)"$(_sm_names)"}; do
          _sm_umount_one "$name" || rc=1
        done
        return $rc
      fi
      name=$2
      if ! _sm_names | grep -qxF -- "$name"; then
        print -u2 "sm: no mount named '$name'"
        return 1
      fi
      if [[ $1 == cd ]]; then
        builtin cd -- "$SM_ROOT/$name"
      else
        _sm_umount_one "$name"
      fi ;;
    -*) _sm_usage >&2; return 1 ;;
    *) _sm_mount "$1" "$2" "$identity" ;;
  esac
}

_sm_complete() {
  local -a hosts names
  names=(${(f)"$(_sm_names)"})
  hosts=(${(f)"$(awk 'tolower($1)=="host"{for(i=2;i<=NF;i++) if($i !~ /[*?!]/) print $i}' ~/.ssh/config 2>/dev/null)"})
  if (( CURRENT == 2 )); then
    compadd -- -i ls cd umount $hosts
  elif (( CURRENT == 3 )) && [[ $words[2] == -i ]]; then
    _files
  elif (( CURRENT == 3 )) && [[ $words[2] == (cd|umount) ]]; then
    compadd -- $names
  elif (( CURRENT == 4 )) && [[ $words[2] == -i ]]; then
    compadd -- $hosts
  fi
}
(( $+functions[compdef] )) && compdef _sm_complete sm

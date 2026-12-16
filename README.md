# sm

- zsh wrapper for `sshfs` on Linux.
- Mounts remote directories under `~/mnt` with short names.
- Commands: mount, list, enter, unmount.

---

## Requirements

- zsh
- `sshfs`
- `fuse3` (`fusermount3`)
- `findmnt`, `timeout`, `awk`, `grep`, `ls`, `mkdir`, `rmdir`

---

## Install

### zsh

```bash
mkdir -p ~/.config/zsh
cp sm.zsh ~/.config/zsh/
```

`~/.zshrc`:

```zsh
autoload -Uz compinit && compinit
source ~/.config/zsh/sm.zsh
```

- `source` line must come after `compinit` for Tab completion.
- If `~/.zshrc` already initializes completion, add only `source ~/.config/zsh/sm.zsh`.

```bash
exec zsh
```

### Uninstall

```bash
sm umount
```

- Remove `source ~/.config/zsh/sm.zsh` from `~/.zshrc`.
- Delete `~/.config/zsh/sm.zsh`.

---

## Usage

| Command | Action |
| --- | --- |
| `sm [-i <key>] <host>[:path] [name]` | mount (default: remote home, `~/mnt/<host>`) |
| `sm ls` | list mounts |
| `sm cd <name>` | enter a mount |
| `sm umount [name]` | unmount one, or all |

### Mount

```bash
sm alice@web                              # ~/mnt/web
sm alice@web:/srv/data                    # ~/mnt/web
sm alice@web:/srv/data data               # ~/mnt/data
sm web                                    # ~/mnt/web
sm -i .ssh/keys/shell dekomori@10.0.0.189 # ~/mnt/10.0.0.189
```

- Default name: host without `user@` prefix.
- `-i <key>`: passes `IdentityFile=<key>` to `sshfs`; key must be readable; relative paths resolved from current directory.
- Allowed names: letters, digits, `. _ @ -`.
- Non-empty local directory: mount refused; local files are never hidden.
- Existing mount name:
  - same remote: reports already mounted.
  - different remote: asks for another name.
  - unresponsive: attempts lazy unmount and remount.
- `sshfs` options: `reconnect,ServerAliveInterval=15,ServerAliveCountMax=3,idmap=user`.

### SM_ROOT

Set before sourcing `sm.zsh` in `~/.zshrc`:

```zsh
export SM_ROOT="$HOME/ssh-mounts"
source ~/.config/zsh/sm.zsh
```

- Default: `~/mnt`.

### List and enter

```bash
sm ls       # show mount names and sources
sm cd web   # enter ~/mnt/web
```

- Any `fuse.sshfs` mount directly under `~/mnt` (or `SM_ROOT`) counts as an `sm` mount, even if mounted outside `sm`.

### Unmount

```bash
sm umount web   # unmount one
sm umount       # unmount all
```

- Inside the mount: changes to `$HOME` first.
- Busy, responding mount: left mounted, reported busy.
- Dead mount: lazily force-unmounted.

### Tab completion

- Requires `compinit` loaded before sourcing `sm.zsh`.
- First argument: `-i`, `ls`, `cd`, `umount`, and non-wildcard host aliases from `~/.ssh/config`.
- After `sm -i`: completes key files, then host aliases.
- Second argument to `sm cd` / `sm umount`: active mount names.

---

## Testing status

- `zsh -n sm.zsh` passes.
- Tested with stand-in versions of `sshfs`, `findmnt`, `fusermount3`.
- Not yet run against a real SSH server; try one host first.
- Untested: busy mounts, dead connections, Tab completion.

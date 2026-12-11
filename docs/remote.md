# Named remote editors

Use `:Remote NAME` when the VM should own the editor, its environment and its files. Use `:Remote` for a picker, or Tab to complete a preset name. Ordinary `:connect ssh://…` is unchanged: that workflow copies your config and starts a `nvim-remote` editor. `:Remote` does **not** copy config, plugins, buffers, environment variables or credentials to the VM.

## On the client (macOS or Linux)

Create `$XDG_CONFIG_HOME/nv-remotes.json` (default `~/.config/nv-remotes.json`), **outside** the Neovim config directory. It is read on each invocation; no restart is needed to change a preset. Example:

```json
{
  "personal": {
    "host": "my-vm",
    "service": "nv-personal.service",
    "socket": "/run/user/1000/nv-personal/editor.sock"
  }
}
```

`host` is a destination for OpenSSH, including an existing host alias. Keep identity files, jump hosts and ports in SSH config. `service` names a systemd **user** unit; `socket` is the absolute socket path on that VM. Presets can share a host and address different editors. The client does not need the remote project, Nix or realm paths.

1. `:Remote personal` asks SSH to `systemctl --user start nv-personal.service`. Start is idempotent: an existing session is not restarted. SSH must work non-interactively; `BatchMode=yes`, no PTY and `RemoteCommand=none` are deliberate. Verify a new host's key through normal SSH before using the command.
2. OpenSSH opens or reuses a private Unix-socket forward on a dedicated control connection. The socket directory is owner-only. No TCP listener, forwarded shell or foreground tunnel process is required. The SSH master lives independently of the first local editor and expires after ten idle minutes.
3. nv probes the **forwarded** editor over RPC. Only after a reply does it request native `:connect` to that socket. Native checks (such as unsaved local edits) still apply. The reported PID identifies the actual server.

Use `:detach` to leave the editor running, then run `:Remote personal` from local nv to resume it. `:qall` ends the remote editor. Starting a service again after quitting or rebooting gives you a **new** editor, not the old buffers.

## On the VM (systemd user manager)

Any user service that runs a compatible Neovim and listens on a private Unix socket can be a destination. **Only the example unit requires Monarch.** It sources the VM's Bash session settings, changes into its declared realm root, and invokes the managed helper in command mode. The helper enters `nix develop` before executing the installed `nv` launcher, which adds the editor tools and selects the VM's `nv` profile.

For this example the VM must have `~/.config/monarch/session.local.sh`, `~/.nix-profile/bin/nv`, and Nix on the service's PATH. From this checkout on the VM:

```sh
mkdir -p ~/.config/systemd/user
install -m 0644 contrib/systemd/nv-monarch.service ~/.config/systemd/user/nv-personal.service
systemctl --user daemon-reload
systemctl --user enable --now nv-personal.service
printf '%s/nv-personal/editor.sock\n' "$XDG_RUNTIME_DIR"
```

The unit name determines the private runtime directory. Use the printed socket in the client preset. To start at boot without logging in, the user manager needs lingering (`loginctl show-user "$USER" -p Linger`); consult the VM administrator if disabled. Confirm from the attached UI with `:pwd`, `:echo hostname() getpid()` and `:echo exepath('monarch')`.

## Diagnostics

`:Remote` shows the current phase: SSH/service start, forward, RPC readiness, or UI handoff. **On the initiating client**, `:RemoteLog` opens `stdpath('log')/nv-remote.log` with timestamped stages, host/unit, socket endpoints, remote PID when known, and error details. A handoff request is not a claim that the UI finished attaching. The log stays on that client and may contain private hostnames, paths and SSH diagnostics; review before sharing.

- **SSH or service start:** check `ssh -T -o BatchMode=yes -o RemoteCommand=none HOST true`. If that succeeds, run `systemctl --user status UNIT` and `journalctl --user -u UNIT -n 40 --no-pager` on the VM. Nix, flake, launcher and editor startup errors go to the unit journal.
- **Forward or readiness:** compare the configured socket against the VM's actual socket; verify SSH permits stream-local forwarding. A listening local socket is not proof of a running editor.
- **Native attach refused:** resolve the local Neovim error (for example save modified buffers) and retry. The command does not force a detach or discard edits.

To retire the service, save and quit the editor first, then `systemctl --user disable --now UNIT` on the VM. Remove the corresponding client preset.

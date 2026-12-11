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

Run `:Remote` from an nv instance with exactly one attached UI. Headless instances and instances with multiple UIs are refused because native `:connect` acts on the current UI. If the initiating UI has been replaced or is no longer the sole UI at handoff, nv refuses the handoff. Retry from the intended client with only its UI attached.

1. `:Remote personal` asks SSH to `systemctl --user start nv-personal.service`. Start is idempotent: an existing session is not restarted. SSH must work non-interactively; `BatchMode=yes`, no PTY and `RemoteCommand=none` are deliberate. Verify a new host's key through normal SSH before using the command.
2. OpenSSH opens or reuses a private Unix-socket forward on a dedicated control connection. The socket directory is owner-only. No TCP listener, forwarded shell or foreground tunnel process is required. The SSH master lives independently of the first local editor and expires after ten idle minutes.
3. nv probes the **forwarded** editor over an untrusted RPC channel. Only after a reply does it request native `:connect` to that socket. Native checks (such as unsaved local edits) still apply. The logged PID is the one reported by the editor that answered the probe.

`:Remote` returns after starting local setup; you can keep editing while it waits on SSH or between readiness probes. Only one setup can be pending in the initiating nv. Run `:RemoteCancel` there to cancel it before native `:connect` begins, then retry after local cleanup. Cancellation stops the local setup task and any pending SSH child; it does **not** undo a service start or forward the VM or SSH master has already accepted. It does not stop or restart the remote editor, tear down an established tunnel, or detach anyone already connected.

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

- **SSH or service start (110s timeout):** check `ssh -T -o BatchMode=yes -o RemoteCommand=none HOST true`. If that succeeds, run `systemctl --user status UNIT` and `journalctl --user -u UNIT -n 40 --no-pager` on the VM. Nix, flake, launcher and editor startup errors go to the unit journal.
- **SSH forward (10s timeout):** verify the control connection and that SSH permits stream-local forwarding. Timed-out or cancelled local SSH commands can take a moment to exit.
- **RPC readiness (10s budget):** compare the preset socket against the VM's actual socket. A listening local socket is not proof of a running editor. Each RPC request is synchronous and can briefly pause the client (up to 1s per request); nv yields between failed probes and retries within the deadline.
- **Native handoff refused:** if `:connect` returns without detaching the initiating UI, nv treats it as a refusal, even if no error was raised. Resolve the local issue (for example save modified buffers or accept the native confirmation) and retry. The command does not force a detach or discard edits.

To retire the service, save and quit the editor first, then `systemctl --user disable --now UNIT` on the VM. Remove the corresponding client preset.

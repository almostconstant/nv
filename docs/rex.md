# Rex from Lua

Requires Neovim 0.13+ and the local `rex` CLI (tested with Rex 1.0.1, API
revision 31). Loading these modules starts nothing. Run Rex I/O and picking
inside a caller-owned `vim.async` task. They suspend the task while Neovim
continues editing. Named targets and region reads are synchronous.

See the [runnable round trip](rex-example.md) to choose a terminal, paste
a selection, review a snapshot and explicitly send part of it back.

```lua
local rex = require("nv.rex")
local task = vim.async.run(function()
	local r, err = rex.connect()
	if not r then return nil, err end
	local session, lookup = r:resolve("session", "work")
	if not session then return nil, lookup end
	local block, launch = r:spawn({ in_session = session }, {
		argv = { "git", "status", "--short" },
		cwd_hint = repo, -- supplied by the caller for this host
		keep_open = true,
	})
	if not block then return nil, launch end
	return r:wait(block, { timeout_ms = 30000 })
end)
```

Calls return a value or `nil, err`. A successful list can be empty. See
[errors](#errors) before retrying an operation with side effects.

## Choosing a target

- `rex.connect()` returns a handle for the running local server. It accepts
  an absolute `unix:///...` address in `REX_SERVER`, uses the CLI's local
  default when unset, and returns `unavailable` for other addresses or an
  unreachable server. Autostart is disabled.
- `r:sessions()` and `r:apps([session])` return lists of `{ref, label?}`.
  An app is a connected Rex app client. The optional session filters by
  attachment only during discovery. Temporarily lost clients are excluded.
- `r:resolve(kind, query [, session])` returns one ref. Supply a session for
  `window` and `block`, optionally for `app`, and never for `session`.
  Use a full ID or a complete case-insensitive label. ID prefixes reserve
  the query for ID matching, even when malformed. A number can match a
  label. There is no position, ID suffix, or focus fallback. Blank queries
  give `invalid_argument`. Expect `not_found` or `ambiguous` with
  `err.candidates` containing the matching list entries.
- `r:inherited_block()` resolves the editor process's `REX_BLOCK` in its
  observed session. A missing or dead hint gives `no_inherited_block`.
  After `:Remote`, a UI can display a different block or server. This hint
  cannot identify the pane someone is using.

Refs expose `kind` and full `id`. Window and block refs also expose a
`session` ref. Keep them read-only and use Lua `==` within one handle.
Repeated selections compare equal for the same kind, ID and session.
Other handles' refs give `invalid_argument`. A vanished session, a block
or window outside its selected session, or a replaced server gives
`stale_target`. Resolve again explicitly to follow a transfer.

Each request checks `server.status.instance_id` on the same `rex do`
control connection that sends the operation. Session mutations carry the
original `session_id` and explicit anchor, window or block ID where applicable.
Rex checks membership when applying the request. An app action carries
the selected `client_id`. No operation follows a transfer, changes
permissions, or switches clients.

### Picking a terminal

`require("nv.rex.pick").block(r [, opts])` returns the original block ref
on explicit choice. Only this call needs Mini Pick. It lists attached
terminal blocks with a window across sessions, including the editor's
own block if eligible. The list and preview show session and block labels
and full IDs. A label never opens a file. Split, tab and marked choices
are disabled.

Supply a session ref in `opts.session` to narrow discovery. A synchronous
`opts.filter(item)` sees each eligible entry from `r:blocks` with an extra
`session` field containing its `r:sessions` entry. Return a truthy value
to keep it. A thrown error gives `failed`. Discovery errors propagate,
including `stale_target` for a vanished session. A later Rex call checks
the selected ref again.

Missing Mini Pick gives `unavailable` before discovery. No matches give
`not_found`. Another picker active at launch gives `conflict`. Dismissal,
interruption and programmatic stop without a choice give `cancelled`.
Closing the task suppresses pending launches and results and closes only
its own picker. Resuming the picker cannot complete the call. Neither
picking nor resuming binds a name, changes Rex focus or exchanges text.

### Remembering exact targets

Use `local targets = require("nv.rex.targets")`. Names are nonblank,
case-sensitive strings kept verbatim for this Neovim process. There is
no active name or automatic removal of stale refs.

- `targets.set(name, r, block)` checks ownership locally for any block,
  creates or replaces the binding and returns the pair.
- `targets.get(name)` returns the pair.
- `targets.list()` returns a new sorted list of names.
- `targets.delete(name)` removes one binding and returns true.

Each pair is a fresh `{server = r, block = block}` with the original
identities. Get it once before yielding. Replacement or deletion leaves
earlier pairs intact. Missing names give `not_found`. Failed calls leave
bindings unchanged. None of these calls contacts Rex.

## Reading state

`r:view(session)` returns `{session, revision, active_window?, windows}`.
Compare revisions only within that session and server instance. Windows
are in tab order and contain `{ref, label?, focused_block?, layers,
tiled_zoom?, floating_zoom?}`. The two zoom refs can coexist. Each layer
has `{kind, bounds, state?, layout}`. Bounds and node rectangles use Rex's
four-number arrays. A leaf is `{rect, block}` with a block ref. A split
is `{rect, direction, ratio, before, after}` with two child nodes.

`r:blocks(session)` lists `{ref, label, creator?, flavor?, window?}`.
Detached blocks have no window ref.

`r:inspect(block, fields)` returns `{block, values, unavailable}`. Pass a
list of the names below. Each name appears in values or has the reason
`unsupported` or `unreported` in unavailable. Unknown names give
`invalid_argument`. Fields can describe different instants. Losing the
target or connection fails the whole read.

| Field | Value |
| --- | --- |
| `description` | `{label, creator?, flavor?, host_id?, owner?}`. The owner is a client ID. Host identity describes filesystem visibility. |
| `cwd`, `title` | `{value, reporter?}` with optional `{name, pid}`. The title defaults to `""`. A reported path or file URL can be remote or outdated. It is never expanded, opened or applied to Neovim. |
| `process` | `{child?, foreground?, ancestors}`. Descriptors expose only `{name, pid, cwd?}`. |
| `last_exit` | Observed child exit, otherwise unreported on a terminal. |
| `size` | Applied `{columns, rows, cell_width_px, cell_height_px}`. |
| `modes` | `{screen, modes}` with `primary` or `alternate` and Rex's list of mode flags. |
| `status` | List of `{state, updated_at, id?, app?, kind?, progress?}`. The root record has no ID. An empty list says nothing about activity. |
| `ports` | `{ports, processes, partial, truncated}`. Match Rex TCP entries `{address, port, protocol, first_seen_at, pid?}` to process descriptors by PID. Missing ports can still be open if either flag is true. |

`r:capture(block, {max_bytes = n})` returns `{text, truncated}`. It reads
a plain-text prefix of screen and scrollback, or just the current screen in
alternate mode. The prefix ends on a UTF-8 boundary within the positive
integer byte limit. A block without terminal text gives `unsupported`.

## Reading a region

Use `local region = require("nv.region")` in the current buffer **before**
yielding. These reads preserve editor state and require neither Rex nor
Mini Pick.

- Call `region.motion(kind)` inside `operatorfunc` for a completed `g@`.
  Pass `char`, `line` or `block`. Both operator marks `'[` and `']` are
  inclusive even with `selection=exclusive`.
- `region.selection()` uses the last completed Visual mode, the saved
  marks `'<` and `'>`, and the current value of `selection`.

Both return the rows from Neovim's `getregion()` joined with LF, preserving
whitespace and empty rows without adding a terminator. A single empty
line gives `""`. Missing or invalid marks, unknown kinds and embedded NUL
give `invalid_argument`.

Saved endpoints can lose the intent of a blockwise `$`. With lines `ab`,
`abcdef`, `ab` and `selection=inclusive`, start at the first column of
the first line. Both `<C-v>jj$` and `<C-v>jjll` save the same marks.
The middle row reads as `abc` in both cases. A Visual yank of the first
rectangle would have included all of `abcdef`.

## Sending terminal input

These calls require a terminal block from the same handle. A nonterminal
gives `unsupported`. They never append Enter or a newline. A return value
of true confirms Rex's acknowledgement only. The receiver may still be
processing the input or ignore it entirely.

| Call | What Rex acknowledges |
| --- | --- |
| `r:send(block, text)` | A terminal `write` of exactly `#text` literal bytes, including controls. A missing or mismatched count gives `protocol`. |
| `r:paste(block, text)` | One native `block.event` paste. Terminal modes control the encoding. With bracketed paste off Rex 1.0.1 can turn LF into Return. |
| `r:send_key(block, key [, opts])` | A direct `block.event` press followed by the matching release, bypassing client bindings. |

Text must be nonempty UTF-8 without NUL. Use a nonblank Rex physical
key name, an optional Rex modifier string `opts.mods` (default `""`) and
an optional Unicode scalar `opts.unshifted_codepoint` (default 0).
Key and modifier strings must also be UTF-8 without NUL. Unknown option
fields are ignored. Rex validation failures give `invalid_argument`.
Rex can acknowledge unfamiliar names. Supply the layout's codepoint
for printable keys, especially in enhanced keyboard mode. Use send or
paste for literal text.

```lua
r:send_key(block, "enter")
r:send_key(block, "key_c", { mods = "ctrl", unshifted_codepoint = 99 })
```

The pair is non-atomic. Only after press acknowledgement does the helper
send release on the same connection with the original session and block
IDs. A reported release failure confirms the press in `err.message` and
sets `err.outcome_unknown = true`. If the helper's final reply is lost,
Neovim cannot confirm either phase. Input is never retried, even for a
short write. Check the receiver before considering another attempt.

## Acting on a target

- `r:spawn(placement, program)` returns the new terminal block ref. Use
  `{in_session = session}` for a new window or `{beside = block, side = side}`
  for a split to the left, right, above or below. Supply a nonempty
  `program.argv` list of literal UTF-8 strings without NUL. The executable
  name must be nonempty. Rex starts it directly with login mode disabled.
  Rex may resolve a bare name such as `git` to an absolute path in `argv[0]`.
  All subsequent arguments pass through literally. Optional `label` names the
  block and `cwd_hint` suggests a starting directory. `keep_open` and
  `focus` default to false. Set `keep_open` to retain the block for a later
  wait. The first window becomes active even without requesting focus.
  A detached anchor or layout limit gives `conflict`.
- `r:focus(block_or_window)` returns true. It can change zoom or the active
  window in the session. A detached block gives `conflict`. App display
  selection stays separate.
- `r:wait(block, {timeout_ms = n})` returns the terminal child's observed
  exit, including an earlier exit. This covers the launched process only.
  A positive integer deadline can expire with `timeout`. A nonterminal
  gives `unsupported`. Timing out or cancelling the task leaves the child
  running. Wait, last_exit and child-exit events share the same result,
  `{exit_code = n}` for any nonnegative code or `{no_exit_code = true}`
  for termination without a code.
- `r:actions(app)` lists `{name, args_schema}`. An absent schema is an
  empty object. A temporarily lost app gives `unavailable`, a departed
  one gives `stale_target`.
- `r:act(app, name, args)` returns `{app, result?}` after acknowledgement.
  Pass a Lua object of arguments. Use strings, booleans, numbers,
  objects and nonempty lists. Empty tables represent objects, including
  `{}` for no arguments. JSON nulls are rejected. Rex checks the
  schema before dispatch. An unadvertised action gives `unsupported`,
  invalid arguments give `invalid_argument`, and an explicit refusal gives
  `refused`. Relative actions use that app's current focus. The server's
  ten-second reply deadline starts at the front of the queue. An app
  already known to be lost gets no dispatch. Loss during dispatch gives
  `unavailable` with an uncertain outcome.

Rex Lua converts action schemas and results to Lua tables. It can drop
JSON nulls, shift array positions and turn empty arrays into objects.
For example, `[1, null, 3]` can become `[1, 3]`. Avoid relying on these
distinctions when interpreting an acknowledgement.

## Watching changes

`r:watch(target, names, on_event, on_close)` returns a subscription for a
session or a block. Pass a nonempty list of event names. An unknown name
or a session-only event on a block gives `invalid_argument`. Failed or
cancelled startup leaves no subscription and runs neither callback.
After success the subscription outlives the creating task.

Each `on_event(event)` runs in its own async task. Events on one
subscription are delivered serially, even across yields. An event contains
`{name, session, block?, window?, data}` with refs as of the event. There
is no initial snapshot, replay or guarantee of continuity with a separate
read.

| Name | Data |
| --- | --- |
| `session_view_changed` (session only) | `{revision}`, possibly out of order. Reread the view. |
| `block_closed` | Empty. The block left this session, possibly by transfer. |
| `terminal.child_exited` | Observed child exit. |
| `terminal.bell`, `terminal.pwd_changed`, `terminal.title_changed`, `terminal.process_changed`, `terminal.size_changed`, `terminal.ports_changed`, `terminal.program_status_changed`, `terminal.program_status_removed` | Empty. Inspect the relevant fields when needed. |

`subscription:close()` takes no task and returns no values. It is safe
inside a callback and safe to repeat. It discards queued events, including
a pending close event, and lets an active callback finish. Release shared
state in `on_close(reason)`, which runs once after delivery stops. Explicit
close wins until that callback starts and supplies `closed`. Other reasons
are `target_gone`, `disconnected`, `callback_error`, and `delivery_lost`
(including overflow beyond 1,024 queued events). A block watch delivers a
requested, observed `block_closed` before `target_gone`. Session watches
survive member departures. Watches never reconnect.

## Errors

Use `err.kind` for decisions. `err.op` names the public operation,
`err.message` is suitable for display and `err.target` can identify the
ref. Shared failures include `invalid_argument`, `stale_target`,
`unavailable`, `disconnected`, `unsupported`, `refused`, `timeout`,
`protocol` for unreadable replies, and `failed` for other Rex failures.
The library does not notify or log diagnostics, arguments or captured
text. Treat labels, action results and captures as private caller data.

Spawn, focus, act and terminal input can return
`err.outcome_unknown = true` when an effect cannot be ruled out. A lost
reply or app timeout can mean the effect happened or will happen later.
Reread state where useful. Never infer that an unchanged view makes a
retry safe. The library never retries or rolls back. Closing a Neovim
task cancels at a checkpoint and can prevent the next line from running.
It gives no assurance that Rex cancelled an accepted request.

## Linux integration check

With Neovim 0.13.0, Rex 1.0.1, Git and Python 3.10+ on PATH, run
`bash tests/rex.sh` from the checkout. The test extracts Mini Pick at the
lockfile revision from nv's local mini.nvim clone. Set `NV_REX_MINI` to a
different clone containing that commit if needed.

The suite uses a temporary local socket, state and config. It verifies
module paths and the observer's server identity before mutations. Raw
PTY receivers record the input bytes. Two fixture clients exercise app
responses without a desktop or mobile app.

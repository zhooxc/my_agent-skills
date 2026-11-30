---
name: omnicom-serial
description: Drive the OmniCOM serial-port tool and its running GUI window through OmniCOM's JSON CLI - enumerate ports, send and receive, run scripted sessions, transfer files over X/Y/ZMODEM, pulse DTR/RTS to reset a board, read the window log and VT100 screen, inject terminal keys, and fall back to screenshot/click/type/keys against the window when the CLI cannot express the step. This skill should be used when a task mentions OmniCOM, serial debugging, a COM port, AT commands, baud rate, firmware download over serial, board reset, capturing a serial log, or automating the OmniCOM window from an agent.
---

# OmniCOM serial control

OmniCOM ships an agent-facing CLI: `stdout` is exactly one JSON document per line, `ok` is the only
authority, and the exit code equals `ok` (1 = a command reported `ok:false`). Two layers exist; use
them in this order:

1. **JSON CLI** (`cli ...`) - everything protocol-level: ports, send/expect, sessions, transfers,
   control lines, log, screen, stats.
2. **Window helper** (`scripts/winui.ps1`) - only for what the CLI cannot express: confirming what a
   human sees, a plugin page that is not instantiated yet, a native dialog blocking the window.
   Never script the window when a CLI verb exists.

All facts below were verified against **OmniCOM 1.1.7** on Windows (see `references/cli-contract.md`
for the flag matrix and the two known upstream defects). `scripts/regress-windows.ps1` replays that
verification against a local install: 27/27 green on 2026-11-30 (OmniCOM 1.1.7, `-IncludeGui`).

**Scope of this skill:** a Windows host driving OmniCOM locally. For the Linux-host variant that
reaches the same tool through WinLinuxBridge (`wl`), see [`../win-omnicom/`](../win-omnicom/SKILL.md);
that one has not been re-verified on 1.1.7 yet.

## 0. Resolve the entry point, never hard-code one path

The install directory is relocatable. `scripts/oc.py` resolves it in this order: `--home`, the
`OMNICOM_HOME` environment variable, `D:\Fatmear\OmniCOM`, `C:\Fatmear\OmniCOM`, the current
directory, then the script's own tree.

`OMNICOM_HOME` is **this skill's** convention - OmniCOM itself never reads it; the hard-coded
candidates live in `HINTS` at the top of `scripts/oc.py` (edit them, or export `OMNICOM_HOME`).
OmniCOM's own variables are `OMNICOM_DATA_DIR` (data root) and `OMNICOM_CLI_DIRECT=1` (force direct
mode).

Three equivalent entry points, all run inside the install directory:

```powershell
.\OmniCOM.cmd cli info                     # 1.1.7 branches on "cli" and exits with the CLI's code
.\runtime\python.exe OmniCOM.pyz cli info  # most robust; use this in automation
.\console.cmd cli info                     # keeps the console, shows a traceback
```

`cli` is mandatory: without it the launcher `start`s the GUI detached and stdout is lost. If a
launcher ever swallows stdout, call `runtime\python.exe OmniCOM.pyz` directly - that path is
independent of the `.cmd` branch.

When `cli info` reports `window.running=true`, every later command answers `"via": "window"` and is
executed inside that window - same log, same counters, same recording file the user sees.

## 1. Opening moves, every session

```powershell
& $py OmniCOM.pyz cli info                # runtime, data_dir/logs_dir/received_dir, window state
& $py OmniCOM.pyz cli ports --demo        # real ports plus the virtual DEMO port
& $py OmniCOM.pyz cli state --port COM7   # open?, which options, byte counters, control lines
```

`state` is the only safe way to look before you touch: `connected`, `opts`, `lines`, `stats`,
`recording`, `seq`. `lines` (the verb) is broken on 1.1.7 - see the defect list.

## 2. Command surface

| Goal | Command |
| --- | --- |
| Send a line, wait for a reply | `cli send --port COM7 --data "AT+CGMR" --expect OK --wait 2` |
| Send raw hex | `cli send --port COM7 --hex "01 03 00 00 00 01" --wait 0.5` |
| Collect for a while | `cli read --port COM7 --timeout 2 --record` |
| Stream lines as NDJSON | `cli monitor --port COM7 --duration 5 --grep ERROR --limit-lines 20` |
| Reset the target board | `cli reset --port COM7` (DTR low 120 ms then high; `--line rts --low-ms 40`) |
| Move control lines | `cli lines --port COM7 --line-dtr off` - **fails on 1.1.7 window mode**; use `open`/`session` `set`/`line` step |
| Firmware transfer | `cli transfer --port COM7 --proto y --dir send --file C:\fw\app.bin` |
| Raw file, no protocol | `cli send-file --port COM7 --file C:\fw\app.bin` |
| Read the window log | `cli log --limit 40 --grep OK` |
| Read the VT100 screen | `cli screen --scrollback 20` |
| Send terminal keys | `cli keys --port COM7 --key up` / `--keys "\x1b[A"` / `--hex 1b5b41` (port must be open) |
| Open/close inside the window | `cli open --port COM7 --baud 921600` / `cli close` |
| Byte counters | `cli stats` / `cli stats --reset` |
| Hardware-free self check | `cli selftest` (33 checks; all green means the environment is intact) |

Serial options (`--baud --bytesize --stopbits --parity --flow --dtr --rts --line-dtr --line-rts
--dsrdtr --open-timeout --lock-timeout --direct --window`) exist on `send read monitor session
send-file transfer lines reset open`. `keys state close log stats screen` take `--port`/`--window`
only. `info ports selftest` take no port at all. `--port` is mandatory on every port verb - there is
no "current port" memory; `send --data AT` alone returns `缺少 --port（或 --ports）`.

Four `send` flags decide whether a result is trustworthy: `--expect S` (required substring,
repeatable), `--drain-ms N` (discard stale bytes first), `--settle S` (return once input goes quiet,
for firmware that does not echo), `--ok-if-silent` (only when **zero** bytes arrived; it cannot turn
a wrong-reply timeout into success).

Changing the speed of an open port: `open --baud` while connected is a no-op that echoes the old
opts. `close`, then `open --port COM7 --baud 921600`. Inside `session`, a `set` step hot-changes
baud/parity/control lines without reopening.

## 3. Prefer one `session` over ten `send` calls

One port open, one step list, one JSON:

```json
{"port": "COM7", "baudrate": 921600, "steps": [
  {"note": "reset and wait for boot"},
  {"pulse": {"line": "dtr", "low_ms": 120}},
  {"drain": 3, "limit": 200000},
  {"send": "AT+CGMR", "wait": 1, "expect": ["OK"]},
  {"record": "start"}, {"delay": 2}, {"record": "stop"},
  {"transfer": {"proto": "y", "dir": "send", "file": "C:/fw/app.bin"}}
]}
```

Step kinds: `note` `delay` `set` (hot-change baud/bytesize/stopbits/parity/dtr/rts/rtscts/xonxoff/
dsrdtr) `line` (DTR/RTS only, no reopen) `lines` (read only) `pulse` `send` (`send_hex`/`line_end`/
`wait`/`expect`/`expect_regex`/`drain_ms`/`raw`/`limit`) `expect` `drain` `record` `send_file`
`transfer` `reset_input`.

```powershell
& $py OmniCOM.pyz cli session --port COM7 --script .\steps.json
& $py OmniCOM.pyz cli session --port COM7 --script -    # read the script from stdin
```

The step file must be UTF-8 **without a BOM**. A BOM makes OmniCOM answer `ok:false` with an
unreadable-script message and exit 1. Write it with
`[IO.File]::WriteAllText($p, $s, (New-Object System.Text.UTF8Encoding($false)))`;
`Set-Content -Encoding UTF8` writes a BOM in Windows PowerShell 5.1. `scripts/oc.py steps <file>`
strips it and prints the normalized path.

`session` has **no** `--opts` flag - per-step or top-level `baudrate` only. Execution stops at the
first failing step (`steps_run` < `steps_total`) unless `--continue-on-error`; a failed required step
makes the top level `ok:false`, exit 1, while the remaining steps still run.

## 4. One serial port, shared with the GUI

- A window exists -> `"via": "window"`, plus `window_pid` / `window_slot` / `window_serial` telling
  you which window carried the traffic.
- No window -> `"via": "direct"`, the CLI owns the port (`--direct` or `OMNICOM_CLI_DIRECT=1` forces it).
- Several windows: selection is by port - a window already holding that port wins, then an idle
  window, then a direct connection. `--window PID` pins one window.
- If the user closes the port in the GUI, a running CLI call ends immediately with a
  `port error: window closed ... CLI binding ended` message; re-issue the command.
- Concurrent CLIs on one port queue on `<data>\locks\COMx.lock`, bounded by `--lock-timeout 20`.
- The CLI and the window must share the same `omnicom-data\`, otherwise the CLI silently goes direct.

## 5. Budget the output, split the long jobs

A long capture must not land in the agent's context raw. Pick the smallest view that answers the
question, and always keep the full bytes on disk:

- Bound the window: `monitor --duration 5` per slice (re-arm it), `--limit-lines 20`,
  `send --max-bytes 4096`, `read --timeout 2` (not 60), `log --limit 40`, `screen --scrollback 20`.
- `monitor` prints NDJSON - one event per line (`{"dir":"rx","line":...}` … `{"done":true}`). Pipe it
  through `scripts/oc.py --raw` when another tool parses it; use `--pretty` for a human.
- Turn on `--record` (or the `record` step) once, cite `omnicom-data\logs\traffic-*.log`, and then
  quote only the matched lines. `response.hex` / `response.escaped` / `response.lines` already give
  three views of the same bytes - take one.
- `files[]` bytes are already on disk under `omnicom-data\received\` - report the path and the byte
  count instead of pasting content.
- Prefer `--expect` / `--settle` over `sleep`: they return as soon as the fact is known.

For a multi-minute procedure (boot log, transfer) run it as a background job whose stdout is a file,
then grep that file; do not stream minutes of serial into the conversation.

## 6. Confirm before anything destructive

Destructive or state-changing: `close` (drops the user's connection), `open` on a port the user may
be using, `reset` (reboots their board), `send-file`/`transfer` (writes the target's flash),
`stats --reset` (clears their counters), `session` with `transfer`. Procedure for each:

1. `cli state --port COMx` - is it open, to what, who is recording.
2. Say what you are about to do in one line, then do it in the same turn.
3. Re-read `state` afterwards and report `connected`, `opts`, `stats.rx/tx`, `recording`.

**Retries are not idempotent.** There is no `--request-id` / dedupe knob (verified: the flag is
rejected). Before re-sending a `send-file`/`transfer`/`reset`, read `stats.seq` (rx position) and the
tail of `cli log` to see whether the first attempt actually landed; a retried YMODEM transfer or a
second DTR pulse can leave the target in a different state than the first.

## 7. Window fallback: `scripts/winui.ps1`

Reach for it only when the CLI cannot answer: "what does the window show right now", a plugin page
that has never been instantiated (`cli screen` then returns a blank 24x80 grid), a modal dialog, or a
screenshot for the user. One JSON object per call, `ok` + exit code, same contract as the CLI.

```powershell
$g = '.\scripts\winui.ps1'          # relative to this skill's directory
& $g list                                    # visible top-level windows: hwnd, pid, process, title, minimized, foreground
& $g focus                                   # un-minimize (SW_RESTORE) and force foreground, past the foreground-lock
& $g shot -Path .\omnicom.png                # PrintWindow capture; refuses a minimized window
& $g click -X 400 -Y 120                     # client pixels, real mouse down/up
& $g type -Text "AT+CGMR"                    # paste via clipboard (restores the old clipboard)
& $g keys -Keys "{ENTER}"                    # SendKeys syntax: ^ = Ctrl, % = Alt, {F5}
& $g focus -Restore                          # focus, do the work, hand focus back
```

`focus` reports `foreground` (did the switch take) and `foreground_hwnd`. When it also returns a
`note` about "no foreground window", the input desktop is the lock screen or a disconnected RDP
session: `SetForegroundWindow` cannot take effect there and `click`/`type` will land nowhere. Ask the
user to unlock / reconnect the session instead of retrying. `shot` still works in that state because
`PrintWindow` draws into a memory DC.

Rules that keep it honest:

- `focus` first, `shot` second: a minimized window has no drawable area and `shot` says so. `list`
  surfaces `minimized` and per-window `foreground` so you can tell before trying.
- Coordinates are **client** pixels; the reply also reports the screen point it clicked, so a
  multi-monitor layout is visible in the result.
- `type` pastes by default. SendKeys keystrokes are filtered by the active IME - on a Chinese
  Windows desktop `{`/`%` sequences can compose into unrelated CJK characters. Pass `-Keystrokes`
  only for ASCII you have verified with `shot`.
- Every call is a real input event on the user's desktop: click/type only while the user is not
  driving, and `focus -Restore` when you only needed a look.
- Never use it to do what `send`/`keys`/`session` already do.

## 8. Diagnosis

Match on `ok`, `error` presence and the structured fields. Message text is localized (this build
emits Chinese) - never pattern-match the message itself.

| Symptom | Cause and move |
| --- | --- |
| `ok:false`, port busy / access denied | another owner, often the GUI itself or a second CLI; route through `--window` or pick another port |
| `ok:false`, port cannot be opened (device unplugged) | port does not exist; re-run `ports` and compare VID/PID |
| `ok:false`, expected content not received | raise `--wait`, add `--drain-ms`, or use `read` to inspect raw bytes |
| `ok:false`, receiver handshake / protocol frame timeout | peer not in receive mode, or the wrong protocol |
| `ok:false`, script not readable | step file has a BOM or is not valid JSON - run `oc.py steps <file>` |
| `ok:false`, `串口未打开` on `keys` | the window port is closed; `open` it (or send once) first |
| `ok:false`, `AttributeError: 'WindowSession' object has no attribute 'state'` | upstream 1.1.7 defect in `cli lines`: read `state` instead, or use a `session` `line`/`set` step |
| `unrecognized arguments: --opts` / `--request-id` | those flags do not exist on 1.1.7; use top-level `baudrate` in the step file and verify by reading `stats` |

`silent: true` means zero bytes arrived - neither success nor failure. `cts`/`dsr` = `null` means the
driver cannot see that line, which is not the same fact as "the line is low".

## 9. When the screen looks empty, read the log

`cli screen` reads the VT100 grid of the **terminal plugin** (`plugins.service("terminal")`). If that
plugin page has not been instantiated in the current window, the grid comes back 24x80 and blank
while `cli log` still holds every byte. Use `cli log --limit 40` first; for the character grid,
cursor position or scrollback, have the user open the Terminal page once (or use `winui.ps1 click`
to open it), then call `cli screen`.

## 10. Extend with a plugin, never with UI automation

`PLUGINS.md` documents the plugin API (`plugin.py` + `plugin.json`; plugins register pages, services
and `api.on_rx` subscriptions). `plugins\terminal` and `plugins\transfer` are working examples;
`omnicom-data\plugin-data\` holds plugin state. For a capability the CLI lacks, a plugin service is
more reliable than clicking the window.

## 11. Delivery habits

- Judge by `ok`, not by stderr; stderr is for humans. `oc.py` maps `ok:false` to stderr + exit 1 and
  bad invocations (missing install dir, unreadable step file) to exit 2.
- Keep a `record` step and cite the resulting `omnicom-data\logs\traffic-*.log` path.
- Received files land in `omnicom-data\received\` (or `--save-dir`); verify `bytes` against the sender.
- On a new machine run `cli selftest` first; do not diagnose hardware before 33/33 passes.
- `scripts/regress-windows.ps1` re-verifies this whole document against the installed build (`-IncludeGui`
  adds the window checks). It resolves the install itself, only exercises the virtual `DEMO` port, and
  skips its mutating checks when the window already owns a real port unless you pass `-AllowBusyPort`.
  Run it after an OmniCOM upgrade; a red line means the skill and the build have drifted apart.
- Leave the window as you found it: `close` if you opened, `focus -Restore` if you only looked.

`scripts/oc.py` is a thin wrapper: resolves the install directory, forces UTF-8, converts `ok:false`
into stderr plus exit 1, normalizes (de-BOMs) step files, and offers `--pretty` / `--raw` / `where` /
`steps`. Full flag matrix, field tables and defect notes: `references/cli-contract.md`.

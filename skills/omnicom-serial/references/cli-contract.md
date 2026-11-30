# OmniCOM CLI contract (measured on 1.1.7)

## Output contract

| Item | Guarantee |
| --- | --- |
| stdout | exactly one JSON object; `monitor`, `send --repeat N` (N>1) and `send --ports A,B` emit NDJSON, one object per line |
| success | `"ok": true`, exit code 0 |
| failure | `"ok": false` plus `"error"` (string), exit code 1 |
| usage error | argparse message on stderr, exit code 2 |
| encoding | UTF-8 enforced, never falls back to the system code page |
| payloads | every payload carries `text` / `hex` / `b64` / `escaped` |
| silence | `silent: true` means zero bytes arrived - neither success nor failure |
| interactivity | none: never reads a TTY, never waits for a key |

`via` is `window` (routed into a running GUI) or `direct` (the CLI owns the port). Window mode adds
`window_pid`, `window_slot`, `window_serial`.

## Serial options and where they exist

These flags exist on `send` `read` `monitor` `session` `send-file` `transfer` `lines` `reset`
`open`. `keys` `state` `close` `log` `stats` `screen` take only `--port` / `--window`; `info`
`ports` and `selftest` take no port at all. Verified from `cli <verb> --help` on 1.1.7.

```
--port COM3|DEMO   --baud 115200   --bytesize 5|6|7|8   --stopbits 1|1.5|2
--parity N|E|O|M|S --flow none|rtscts|xonxoff  --dsrdtr / --no-dsrdtr
--dtr / --rts (raise on open; both default low - raising DTR resets CH340/CP210x boards)
--line-dtr on|off  --line-rts on|off   (move the pin in place, no reopen)
--no-auto-reconnect  --open-timeout 6.0  --lock-timeout 20
--direct  --window PID
```

`lines` semantics: `dtr`/`rts` are ours, writable at any time and remembered while the port is
closed; `cts`/`dsr` are read-only and `null` means the driver cannot see that line (not "the line is
low"). Writing `cts`/`dsr`, or passing `--line-dtr maybe`, is a hard error.

## Subcommands

| Subcommand | Key flags | Main result fields |
| --- | --- | --- |
| `info` | - | `version` `python` `pyserial` `serial_available` `data_dir` `logs_dir` `received_dir` `demo_port` `window{running,mode,pid,port,windows[]}` |
| `ports` | `--demo` | `ports[]{name,description,hwid,vid,pid,serial,manufacturer,product,location}` |
| `send` | `--data`/`--hex` `--line-end none|cr|lf|crlf` `--wait` `--expect` (repeatable) `--expect-regex` `--max-bytes` `--limit` `--drain-ms` `--settle` `--ok-if-silent` `--repeat` `--interval` `--ports` | `sent_bytes` `sent_hex` `payload_kind` `elapsed_ms` `response{bytes,hex,text,escaped,lines,b64,truncated}` `matched` `silent` `rx_total_bytes` `tx_total_bytes` |
| `read` | `--timeout` `--max-bytes` `--expect` `--expect-regex` `--record` `--settle` `--ok-if-silent` | `received` `stats` `record{path,bytes}` |
| `monitor` | `--duration` `--grep` (repeatable) `--limit-lines` `--require-newline` | NDJSON `{ok,t_ms,dir:"rx"|"tx",line,escaped}`; final line `{ok,done,lines,stats}` |
| `session` | `--script PATH|-` `--continue-on-error` | `steps_total` `steps_run` `results[]` `stats` |
| `send-file` | `--file` (required) | `sent_bytes`, must equal the file size |
| `transfer` | `--proto x|y|z` `--dir send|recv` `--file` `--name` `--save-dir` `--verbose` | `files[]{name,path,bytes}`, already written to disk |
| `lines` | `--line-dtr` `--line-rts` | `lines{dtr,rts,cts,dsr,open}` `applied` `opts` |
| `reset` | `--line dtr|rts` `--low-ms 120` | both edges with their state; ends high |
| `open` / `close` | shared serial options | snapshot (`connected` `port` `opts` `stats`) |
| `state` | `--window` `--port` | snapshot plus `reconnecting` `recording` `seq` |
| `log` | `--limit 40` `--grep` | `lines[]` `count` `blocks` `window_pid` |
| `stats` | `--reset` | `stats{rx,tx,chunks,txOps}` |
| `screen` | `--scrollback N` | `rows` `cols` `cursor{row,col}` `cursor_visible` `screen[]` `scrollback[]` `text` `title` |
| `keys` | `--key up|down|enter|esc|tab|ctrl-c|f1..` `--keys "\x1b[A"` `--hex 1b5b41` `--wait` `--expect` `--since` | `sent{bytes,hex}` `wait_ms` plus the `send` response fields |
| `selftest` | - | `checks[]` `passed` `total` (33/33 on this machine) plus a recording path |

## Session steps

| Step | Shape |
| --- | --- |
| `note` | `{"note": "..."}` |
| `delay` | `{"delay": 2}` |
| `set` | `{"set": {"baudrate": 921600, "parity": "E", "dtr": true}}` (hot change) |
| `line` | `{"line": {"dtr": false}}` (pins only, no reopen) |
| `lines` | `{"lines": true}` (read only) |
| `pulse` | `{"pulse": {"line": "dtr", "low_ms": 120}}` |
| `send` | `{"send": "AT", "wait": 1, "expect": ["OK"], "line_end": "crlf", "drain_ms": 100, "raw": false, "limit": 65536}`; binary via `send_hex` |
| `expect` | `{"expect": "boot", "wait": 3}` or `{"expect_regex": "^READY"}` |
| `drain` | `{"drain": 4, "limit": 200000}` |
| `record` | `{"record": "start"}` / `{"record": "stop"}` |
| `send_file` | `{"send_file": "C:/fw/app.bin"}` |
| `transfer` | `{"transfer": {"proto": "y", "dir": "send", "file": "C:/fw/app.bin"}}` |
| `reset_input` | `{"reset_input": true}` |

The step file must be UTF-8 without a BOM. With a BOM OmniCOM answers
`{"ok": false, "error": "<unreadable-script message>"}`; `scripts/oc.py steps <file>` normalizes it.

Execution stops at the first failing step unless `--continue-on-error`; the top-level `ok` reflects
the required steps and the exit code follows it.

## Failure causes (message text is localized; match on the cause, not the wording)

| Cause | Meaning |
| --- | --- |
| port busy / access denied | another owner, usually the GUI or a second CLI |
| port cannot be opened | the port does not exist or was unplugged |
| receiver handshake timeout | the peer never sent `C`/`NAK`; put it in receive mode first |
| protocol frame timeout | wrong protocol, or the peer never started |
| expected content not received | `--expect` timed out; raise `--wait`, add `--drain-ms`, or use `read` |
| lock timeout exceeded | another CLI held the port longer than `--lock-timeout` |
| window closed the port | the GUI released the port; the CLI binding ended, re-issue the command |
| script not readable | the step JSON has a BOM or is invalid |
| missing `--port` | `lines` and `reset` require it |
| terminal plugin disabled | enable the `terminal` plugin; `screen` is unavailable until then |

## Paths

- Data root: `<install>\omnicom-data\`
- Recordings: `omnicom-data\logs\traffic-YYYYMMDD-HHMMSS.log`
- Received files: `omnicom-data\received\`
- Port locks: `omnicom-data\locks\COMx.lock`
- Window endpoint: `omnicom-data\control\window-<pid>.json` (`host`, `port`, `token`, `slot`,
  `serial`) - a token-guarded, line-delimited JSON control channel on loopback. Use the CLI; do not
  hand-roll this protocol.
- Settings: `omnicom-data\settings.ini` (`[serial] baud/lastPort`, `[display]`, `[ui]`), per window
  `window-N.ini`
- Command library: `omnicom-data\commands.json`

## Known upstream defects (1.1.7)

| Defect | Evidence | Workaround |
| --- | --- | --- |
| `cli lines` always fails in window mode | `{"error": "AttributeError: 'WindowSession' object has no attribute 'state'", "ok": false}`; in the shipped `omnicom/cli.py` `cmd_lines` calls `session.live_opts()`, and `WindowSession.live_opts()` calls `self.state()`, which only `PortSession` defines | read `cli state --port COMx` (it returns `opts` incl. `dtr`/`rts`); to move a pin use an `open` with `--line-dtr` or a `session` `line`/`set` step |
| `session --opts '{...}'` | `omnicom-cli: error: unrecognized arguments: --opts {baud:9600}` although the shipped `CLI.md` still documents it | put `baudrate`/`parity`/… at the top level of the step file, or use a `set` step |
| `--request-id` (dedupe on retry) | `unrecognized arguments: --request-id abc` - no idempotency key exists | before retrying, compare `stats.seq` and the tail of `cli log` to see whether attempt 1 landed |
| `open --baud X` while already connected | returns the *old* `opts.baudrate` and changes nothing | `close`, then `open --port COMx --baud X`; inside a session use a `set` step |
| `keys` on a closed port | `{"ok": false, "error": "<port not open>"}` | `open --port COMx` (or any successful `send`) first |
| `--ok-if-silent` with a wrong reply | `ok:false`, `silent:false`, `matched:false` - the flag only covers zero bytes | keep it for fire-and-forget writes only |

`OMNICOM_HOME` is **not** an OmniCOM variable (0 occurrences in the shipped docs); it is the
discovery convention used by `scripts/oc.py`. OmniCOM itself reads `OMNICOM_DATA_DIR` (data root) and
`OMNICOM_CLI_DIRECT=1` (force direct mode).

## `scripts/winui.ps1` contract

Window fallback for facts the CLI cannot produce. One JSON object on stdout; exit 1 when `ok:false`.
Requires Windows PowerShell (the script uses `System.Windows.Forms` + `System.Drawing`), run it as
`powershell.exe -NoProfile -ExecutionPolicy Bypass -File winui.ps1 <action> [params]`.

| Action | Params | Result |
| --- | --- | --- |
| `list` | - | `windows[]{hwnd,pid,process,title,minimized,foreground,rect}`, `count`, `foreground_hwnd` |
| `shot` | `-Path out.png` | `path`, `width`, `height`, `mode` (`print` via `PrintWindow`, else `copy`); refuses a minimized window |
| `focus` | `-Restore` | `title`, `pid`, `foreground`, `foreground_hwnd`, `restored` (focus handed back to the previous window), `note` when the input desktop has no foreground window (locked / disconnected session) |
| `click` | `-X -Y` (client px), `-count 2` | `client{x,y}`, `screen{x,y}` |
| `type` | `-Text`, `-Keystrokes` | `length`, `method` (`clipboard-paste` default, `keystrokes` opt-in), `clipboard_restored` |
| `keys` | `-Keys "{ENTER}"` | `keys` (SendKeys syntax: `^` Ctrl, `%` Alt, `{F5}`) |

Common params: `-Title` (substring of the window title, default `OmniCOM`), `-WinPid <pid>`,
`-Wait <ms>` (default 250, settle time after focus). `focus` restores a minimized window with
`SW_RESTORE` and falls back to `AttachThreadInput` when Windows' foreground lock refuses the switch.
Keystroke `type` is subject to the active IME - on a Chinese desktop `{`/`%` sequences can compose
into unrelated CJK characters, so the default path pastes through the clipboard instead.

## `scripts/regress-windows.ps1`

Verifies this document against the installed build. `-InstallDir <path>` overrides discovery,
`-IncludeGui` adds the `winui.ps1` checks, `-AllowBusyPort` permits the mutating checks while a real
port is open. Read-only checks (`info`, `ports`, `selftest`, `log`, `screen`, `stats`, `state`, step-file
normalization) always run; send/open/close/reset/keys checks run on the virtual `DEMO` port only, and
are skipped when the window already owns a non-DEMO port. Exit 0 = every executed check passed.
Last full run on this machine (OmniCOM 1.1.7, `-IncludeGui`): 27/27.
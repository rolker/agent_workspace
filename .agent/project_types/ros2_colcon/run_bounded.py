#!/usr/bin/env python3
"""Run a command with a time limit, ending its whole process group.

Usage: run_bounded.py [--status-file <file>] <limit|none> <grace> -- <command> [args...]

The ros2_colcon adapter's bound on one layer's `colcon test` (issue 643).
<limit> is a positive whole number of seconds, or `none` for no limit;
<grace> is a whole number of seconds (0 or more).

The command starts in a session of its own (so in a process group of its
own), with this process's stdin, stdout and stderr unchanged. "Ending the
group" below means: TERM to the command's whole process group, up to
<grace> seconds for the group to empty, then KILL to the group. Then:

- the limit passes: the group is ended; exit 124;
- this process gets INT, TERM or HUP (one it did not have ignored when it
  started): the group is ended; exit 128 plus the signal's number;
- it gets USR1, the caller's "stop now, gracefully": the group is ended;
  exit 128 plus USR1's number. USR1 can arrive any number of times and
  never shortens the grace, so a caller can forward every signal it gets
  as a USR1 without turning one Ctrl-C (which reaches both the caller and
  this process) into two;
- during a grace, a second INT, TERM or HUP, or a USR2 (the caller's "stop
  now"), sends KILL to the group at once;
- the command ends by itself: whatever it left running in its group is
  ended the same way (a normal exit clears the group too, so nothing a
  test started outlives the run); exit with the command's own status, 128
  plus the number when a signal ended it.

A stop signal that arrives while the group is being ended after a timeout
or a normal exit makes the result the interrupt (128 plus its number), as
if it had come first.

TSTP (a Ctrl-Z at the terminal, unless ignored when this process started)
sends STOP to the command's group, which is in another session and so
gets no TSTP from the terminal, and stops this process; when this process
is continued, it sends CONT to the group. The time spent stopped does not
count toward the limit.

--status-file names a file this process writes its verdict to, one line,
before it exits: `exit <status>` (the command ended by itself), `timeout`,
`signal <NAME>` (INT, TERM or HUP), `stopped` (USR1 or USR2 alone), or
`notrun` (the command could not be started). A command can exit with any
status, 124 and 128 plus a number included, so the exit status alone
cannot tell the caller whether this process acted; the file can.

`none` waits for the command however long it runs, and still ends the
group on a stop signal. The caller (the adapter) stays in its own process
group, so a Ctrl-C at a terminal reaches this process, which ends the
command's group; nothing else reaches it, because it is in a session of
its own.

Why a helper and not timeout(1): the second plan review of issue 643 found
that Ubuntu 26.04's timeout (uutils) sends its grace KILL to its child
only, where GNU's sends it to the group, so a test's grandchild that
ignores TERM outlived the uutils kill; and that the subshell between a
shell and a backgrounded timeout let the shell's wait return before
timeout had finished. This helper owns the group itself and does not use
timeout(1) at all, so it behaves the same on every machine.

Standard library only; the adapter runs it with `python3 -I`.
"""

import os
import select
import signal
import subprocess
import sys
import time

EXIT_TIMEOUT = 124
EXIT_USAGE = 125
EXIT_NOT_RUN = 127
POLL = 0.05
STOP_SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)
USAGE = "usage: run_bounded.py [--status-file <file>] <limit|none> <grace> -- <command> [args...]\n"


def usage(msg):
    sys.stderr.write(f"run_bounded.py: {msg}\n{USAGE}")
    sys.exit(EXIT_USAGE)


def seconds(text, what):
    """A whole number of seconds that a float deadline can hold."""
    value = int(text)
    try:
        float(value)
    except OverflowError:
        usage(f"the {what} is too large: {text}")
    return value


def parse_args(argv):
    status_file = None
    if argv[:1] == ["--status-file"]:
        if len(argv) < 2:
            usage("--status-file needs a file")
        status_file, argv = argv[1], argv[2:]
    if len(argv) < 4 or argv[2] != "--":
        usage("expected <limit|none> <grace> -- <command>")
    limit, grace = argv[0], argv[1]
    if limit == "none":
        limit_s = None
    elif limit.isdigit() and not limit.startswith("0"):
        limit_s = seconds(limit, "limit")
    else:
        usage(f"the limit must be a positive whole number of seconds or 'none', got {limit!r}")
    if not grace.isdigit():
        usage(f"the grace must be a whole number of seconds, got {grace!r}")
    return status_file, limit_s, seconds(grace, "grace"), argv[3:]


def group_alive(pgid):
    """True while any process is in the group (a zombie counts)."""
    try:
        os.killpg(pgid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def signal_group(pgid, sig):
    try:
        os.killpg(pgid, sig)
    except (ProcessLookupError, PermissionError):
        pass


class Bounded:
    def __init__(self):
        self.stops = []  # INT, TERM or HUP received, in order
        self.requested = []  # USR1 or USR2 received, in order
        self.kill_now = False  # USR2 received
        self.suspend = False  # TSTP received, not yet acted on
        self.rfd, self.wfd = os.pipe()
        os.set_blocking(self.wfd, False)
        os.set_blocking(self.rfd, False)
        signal.set_wakeup_fd(self.wfd, warn_on_full_buffer=False)
        # Handlers only record the signal: the wakeup fd wakes the select
        # below, and the main loop acts. SIGCHLD wakes it when the command
        # ends.
        signal.signal(signal.SIGCHLD, lambda s, f: None)
        for sig in STOP_SIGNALS:
            if signal.getsignal(sig) == signal.SIG_IGN:
                continue  # ignored by our caller (nohup, a background job): keep it so
            signal.signal(sig, self.record_stop)
        signal.signal(signal.SIGUSR1, self.record_request)
        signal.signal(signal.SIGUSR2, self.record_request)
        if signal.getsignal(signal.SIGTSTP) != signal.SIG_IGN:
            signal.signal(signal.SIGTSTP, self.record_suspend)

    def record_stop(self, signum, _frame):
        self.stops.append(signum)

    def record_request(self, signum, _frame):
        self.requested.append(signum)
        if signum == signal.SIGUSR2:
            self.kill_now = True

    def record_suspend(self, _signum, _frame):
        self.suspend = True

    def stop_wanted(self):
        return bool(self.stops or self.requested)

    def escalate(self):
        """KILL at once: a second stop signal, or the caller's USR2."""
        return len(self.stops) >= 2 or self.kill_now

    def drain(self):
        try:
            while os.read(self.rfd, 512):
                pass
        except BlockingIOError:
            pass

    def sleep(self, secs):
        """Wait up to `secs`, waking early on any signal."""
        if secs is not None and secs <= 0:
            return
        select.select([self.rfd], [], [], secs)
        self.drain()

    def suspend_if_asked(self, pgid):
        """Act on a TSTP: stop the group and this process; returns the
        seconds spent stopped."""
        if not self.suspend:
            return 0.0
        self.suspend = False
        before = time.monotonic()
        signal_group(pgid, signal.SIGSTOP)
        os.kill(os.getpid(), signal.SIGSTOP)
        # Continued.
        signal_group(pgid, signal.SIGCONT)
        return time.monotonic() - before

    def end_group(self, proc, pgid, grace):
        """TERM the group, wait up to `grace` for it to empty, KILL it.

        Returns once the command (our child) is reaped. The group's id
        stays reserved while any member lives, so signalling it after the
        leader is reaped reaches only what is left of it. A stopped group
        is continued, so it can act on the TERM.
        """
        signal_group(pgid, signal.SIGTERM)
        signal_group(pgid, signal.SIGCONT)
        deadline = time.monotonic() + grace
        while True:
            proc.poll()
            if proc.returncode is not None and not group_alive(pgid):
                return
            if self.escalate():
                break
            left = deadline - time.monotonic()
            if left <= 0:
                break
            self.sleep(min(POLL, left))
        signal_group(pgid, signal.SIGKILL)
        proc.wait()

    def verdict(self, kind, status):
        """The interrupt wins over a timeout or a normal exit."""
        if self.stops:
            sig = self.stops[0]
            return f"signal {signal.Signals(sig).name[3:]}", 128 + sig
        if self.requested:
            return "stopped", 128 + self.requested[0]
        return kind, status

    def run(self, limit, grace, cmd):
        """Returns (verdict line, exit status)."""
        start = time.monotonic()
        deadline = None if limit is None else start + limit
        try:
            # close_fds=False: the command gets every descriptor the caller
            # passed this process, as an exec would give it.
            # pylint: disable-next=consider-using-with  # reaped on every path below
            proc = subprocess.Popen(cmd, start_new_session=True, close_fds=False)
        except OSError as exc:
            sys.stderr.write(f"run_bounded.py: cannot run {cmd[0]}: {exc}\n")
            return "notrun", EXIT_NOT_RUN
        pgid = proc.pid
        try:
            while True:
                if self.stop_wanted():
                    self.end_group(proc, pgid, grace)
                    return self.verdict("exit", proc.returncode)
                # The command ended (poll reaps it): end what it left in
                # its group. The id stays reserved while any member lives.
                if proc.poll() is not None:
                    if group_alive(pgid):
                        self.end_group(proc, pgid, grace)
                    rc = proc.returncode
                    return self.verdict("exit", 128 - rc if rc < 0 else rc)
                stopped_for = self.suspend_if_asked(pgid)
                if deadline is not None:
                    deadline += stopped_for
                    left = deadline - time.monotonic()
                    if left <= 0:
                        sys.stderr.write(
                            f"run_bounded.py: {cmd[0]} ran past its limit of {limit} s;"
                            " ending its process group\n"
                        )
                        self.end_group(proc, pgid, grace)
                        return self.verdict("timeout", EXIT_TIMEOUT)
                else:
                    left = None
                # Wakes on SIGCHLD, any handled signal or the deadline; the
                # 1 s cap only bounds a missed wakeup.
                self.sleep(1.0 if left is None else min(left, 1.0))
        finally:
            # Any path out, an exception included, leaves no group behind.
            if proc.returncode is None or group_alive(pgid):
                signal_group(pgid, signal.SIGKILL)
                proc.wait()


def write_status(path, line):
    if path is None:
        return
    tmp = f"{path}.tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        fh.write(line + "\n")
    os.replace(tmp, path)


def main():
    status_file, limit, grace, cmd = parse_args(sys.argv[1:])
    line, status = Bounded().run(limit, grace, cmd)
    if line == "exit":
        line = f"exit {status}"
    write_status(status_file, line)
    sys.exit(status)


if __name__ == "__main__":
    main()

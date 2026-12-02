#!/usr/bin/env python3
"""Run a command with a time limit, ending its whole process group.

Usage: run_bounded.py <limit|none> <grace> -- <command> [args...]

The ros2_colcon adapter's bound on one layer's `colcon test` (issue 643).
<limit> is a positive whole number of seconds, or `none` for no limit;
<grace> is a whole number of seconds (0 or more).

The command starts in a session of its own (so in a process group of its
own), with this process's stdin, stdout and stderr unchanged. Then:

- the limit passes: TERM to the command's whole process group, up to
  <grace> seconds for the group to empty, then KILL to the group; exit 124;
- this process gets INT, TERM or HUP (one it did not have ignored when it
  started): the same TERM, grace, KILL; exit 128 plus the signal's number.
  A second such signal during the grace sends KILL at once;
- the command ends by itself: whatever it left running in its group gets
  the same TERM, grace, KILL (a normal exit clears the group too, so
  nothing a test started outlives the run); exit with the command's own
  status, 128 plus the number when a signal ended it.

`none` waits for the command however long it runs, and still ends the
group on INT, TERM or HUP. The caller (the adapter) stays in its own
process group, so a Ctrl-C at a terminal reaches this process, which ends
the command's group; nothing else reaches it, because it is in a session
of its own.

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
FORWARDED = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)


def usage(msg):
    sys.stderr.write(
        f"run_bounded.py: {msg}\n"
        "usage: run_bounded.py <limit|none> <grace> -- <command> [args...]\n"
    )
    sys.exit(EXIT_USAGE)


def parse_args(argv):
    if len(argv) < 4 or argv[2] != "--":
        usage("expected <limit|none> <grace> -- <command>")
    limit, grace = argv[0], argv[1]
    if limit == "none":
        limit_s = None
    elif limit.isdigit() and not limit.startswith("0"):
        limit_s = int(limit)
    else:
        usage(f"the limit must be a positive whole number of seconds or 'none', got {limit!r}")
    if not grace.isdigit():
        usage(f"the grace must be a whole number of seconds, got {grace!r}")
    return limit_s, int(grace), argv[3:]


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
        self.pending = []
        self.rfd, self.wfd = os.pipe()
        os.set_blocking(self.wfd, False)
        os.set_blocking(self.rfd, False)
        signal.set_wakeup_fd(self.wfd, warn_on_full_buffer=False)
        # A handler that only records the signal: the wakeup fd wakes the
        # select below. SIGCHLD wakes it when the command ends.
        signal.signal(signal.SIGCHLD, lambda s, f: None)
        for sig in FORWARDED:
            if signal.getsignal(sig) == signal.SIG_IGN:
                continue  # ignored by our caller (nohup, a background job): keep it so
            signal.signal(sig, self.record)

    def record(self, signum, _frame):
        self.pending.append(signum)

    def drain(self):
        try:
            while os.read(self.rfd, 512):
                pass
        except BlockingIOError:
            pass

    def sleep(self, seconds):
        """Wait up to `seconds`, waking early on any signal."""
        if seconds is not None and seconds <= 0:
            return
        select.select([self.rfd], [], [], seconds)
        self.drain()

    def end_group(self, proc, pgid, grace):
        """TERM the group, wait up to `grace` for it to empty, KILL it.

        Returns once the command (our child) is reaped. The group's id
        stays reserved while any member lives, so signalling it after the
        leader is reaped reaches only what is left of it.
        """
        seen = len(self.pending)
        signal_group(pgid, signal.SIGTERM)
        deadline = time.monotonic() + grace
        while True:
            proc.poll()
            if proc.returncode is not None and not group_alive(pgid):
                return
            if len(self.pending) > seen:
                break  # a second signal: KILL at once
            left = deadline - time.monotonic()
            if left <= 0:
                break
            self.sleep(min(POLL, left))
        signal_group(pgid, signal.SIGKILL)
        proc.wait()

    def run(self, limit, grace, cmd):
        try:
            # close_fds=False: the command gets every descriptor the caller
            # passed this process, as an exec would give it.
            # pylint: disable-next=consider-using-with  # reaped on every path below
            proc = subprocess.Popen(cmd, start_new_session=True, close_fds=False)
        except OSError as exc:
            sys.stderr.write(f"run_bounded.py: cannot run {cmd[0]}: {exc}\n")
            return EXIT_NOT_RUN
        pgid = proc.pid
        deadline = None if limit is None else time.monotonic() + limit
        while True:
            if self.pending:
                signum = self.pending[0]
                self.end_group(proc, pgid, grace)
                return 128 + signum
            # The command ended (poll reaps it): end what it left in its
            # group. The id stays reserved while any member lives.
            if proc.poll() is not None:
                if group_alive(pgid):
                    self.end_group(proc, pgid, grace)
                rc = proc.returncode
                return 128 - rc if rc < 0 else rc
            if deadline is not None:
                left = deadline - time.monotonic()
                if left <= 0:
                    sys.stderr.write(
                        f"run_bounded.py: {cmd[0]} ran past its limit of {limit} s;"
                        " ending its process group\n"
                    )
                    self.end_group(proc, pgid, grace)
                    return EXIT_TIMEOUT
            else:
                left = None
            # Wakes on SIGCHLD, a forwarded signal or the deadline; the
            # 1 s cap only bounds a missed wakeup.
            self.sleep(1.0 if left is None else min(left, 1.0))


def main():
    limit, grace, cmd = parse_args(sys.argv[1:])
    sys.exit(Bounded().run(limit, grace, cmd))


if __name__ == "__main__":
    main()

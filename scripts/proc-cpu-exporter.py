"""Prometheus exporter for per-process CPU time, grouped by command name.

node_exporter deliberately has no per-process metrics, and process-exporter
reads far more than this needs (status, io, fd counts, limits): measured at
~390 ms CPU per scrape on hardin versus ~4 ms to read every /proc/<pid>/stat.
This reads only /proc/<pid>/stat, on each scrape.

  proc_cpu_seconds_total{process, mode="user"|"system"}  counter
  proc_count{process}                                     gauge

`process` is the command name, with Nix wrappers unwrapped (".foo-wrapped",
truncated by the kernel to 15 chars, becomes "foo") and all kernel threads
folded into "kernel", so the label matches asahi_gpu_*{process}.

Short-lived processes
---------------------
Sampling live processes alone misses anything that starts and exits between
scrapes. That isn't a small error: in a `make -j12` build of git (116.6 s of
CPU, almost all in sub-second cc1 processes) a 5 s scrape attributed 4% of it.

So CPU is also credited through parents. When a process is reaped, the kernel
adds its entire CPU time (including its own reaped children's) to the
parent's cutime/cstime. Each scrape, for every parent seen in both scrapes:

    reaped share = Δ(cutime, cstime)
                 − what this exporter already credited for the children of
                   that parent which exited since the last scrape

and the remainder (children never seen, plus the part of seen children's
lifetimes after their last scrape) is credited to the *parent's* group. A
build therefore shows up as `make` / `ninja` / `cargo` / `nix-daemon`, next to
any compiler processes that happened to be caught alive.

Counters stay monotonic: an exited process's last-seen time moves into its
group's running total instead of disappearing (which rate() would read as a
counter reset, i.e. a false spike).

Known gaps: a child that is orphaned and reaped by a subreaper is subtracted
from the wrong parent's share (clamped at zero, so never negative); CPU a
process accrued before this exporter first saw it isn't credited, only its
growth afterwards.
"""

import argparse
import os
import re
import time
from collections import defaultdict

from prometheus_client import start_http_server
from prometheus_client.core import REGISTRY, CounterMetricFamily, GaugeMetricFamily

CLK_TCK = os.sysconf("SC_CLK_TCK")
PF_KTHREAD = 0x00200000
# Any truncation of "-wrapped" at the end of a dot-prefixed Nix wrapper name.
WRAPPED = re.compile(r"-(w(r(a(p(p(e(d)?)?)?)?)?)?)?$")


def group_name(comm, flags):
    if flags & PF_KTHREAD:
        return "kernel"
    if comm.startswith("."):
        return WRAPPED.sub("", comm[1:]) or comm
    return comm


class Proc:
    __slots__ = ("group", "ppid", "ut", "st", "cut", "cst", "base_cut", "base_cst")

    def credited(self):
        """(user, system) ticks this exporter has counted on this process's
        behalf: its own time, plus every cutime/cstime increase since it was
        first seen (credited to children or to its own reaped share)."""
        return self.ut + self.cut - self.base_cut, self.st + self.cst - self.base_cst


def read_procs():
    """{(pid, starttime): Proc} for every live process."""
    procs = {}
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open(f"/proc/{pid}/stat", "rb") as f:
                raw = f.read().decode(errors="replace")
        except OSError:  # exited between listdir and open
            continue
        # "pid (comm) state ..."; comm may contain spaces and parens.
        lp, rp = raw.index("("), raw.rindex(")")
        f = raw[rp + 2:].split()
        # Counting from field 3 (state): ppid=4, flags=9, utime=14, stime=15,
        # cutime=16, cstime=17, starttime=22 → indices 1, 6, 11, 12, 13, 14, 19.
        p = Proc()
        p.group = group_name(raw[lp + 1:rp], int(f[6]))
        p.ppid = int(f[1])
        p.ut, p.st, p.cut, p.cst = int(f[11]), int(f[12]), int(f[13]), int(f[14])
        # starttime in the key guards against pid reuse.
        procs[(int(pid), int(f[19]))] = p
    return procs


class ProcCpuCollector:
    def __init__(self):
        self.seen = {}  # (pid, starttime) -> Proc
        self.exited = defaultdict(lambda: [0, 0])  # group -> own ticks of exited processes
        self.reaped = defaultdict(lambda: [0, 0])  # group -> reaped-children share

    def update(self):
        now = read_procs()

        # Exited since the last scrape: keep their own time in their group.
        gone = {key: p for key, p in self.seen.items() if key not in now}
        for p in gone.values():
            acc = self.exited[p.group]
            acc[0] += p.ut
            acc[1] += p.st

        # What was already credited on behalf of each exited process,
        # *including* its descendants that exited in the same interval: if
        # a parent exits right after reaping its children (gcc after cc1,
        # make at the end of a build), its final cutime contains them, and
        # that flows on to its own parent. Charge each exited subtree once,
        # against the nearest parent that is still alive.
        gone_pids = {key[0] for key in gone}
        children = defaultdict(list)
        for key, p in gone.items():
            if p.ppid in gone_pids:
                children[p.ppid].append(key)

        def subtree(key):
            u, s = gone[key].credited()
            for child in children.get(key[0], ()):
                cu, cs = subtree(child)
                u += cu
                s += cs
            return u, s

        credited_by_parent = defaultdict(lambda: [0, 0])
        for key, p in gone.items():
            if p.ppid in gone_pids:
                continue  # counted within its exited parent's subtree
            cu, cs = subtree(key)
            c = credited_by_parent[p.ppid]
            c[0] += cu
            c[1] += cs

        for key, p in now.items():
            prev = self.seen.get(key)
            if prev is None:
                # First sighting: children reaped before now are baseline.
                p.base_cut, p.base_cst = p.cut, p.cst
                continue
            p.base_cut, p.base_cst = prev.base_cut, prev.base_cst
            c = credited_by_parent.get(key[0], (0, 0))
            share = self.reaped[p.group]
            share[0] += max(0, p.cut - prev.cut - c[0])
            share[1] += max(0, p.cst - prev.cst - c[1])

        self.seen = now

    def collect(self):
        self.update()

        totals = defaultdict(lambda: [0, 0])
        for src in (self.exited, self.reaped):
            for group, (u, s) in src.items():
                totals[group][0] += u
                totals[group][1] += s
        counts = defaultdict(int)
        for p in self.seen.values():
            totals[p.group][0] += p.ut
            totals[p.group][1] += p.st
            counts[p.group] += 1

        cpu = CounterMetricFamily(
            "proc_cpu_seconds", "CPU time used by processes in this group, including reaped children not otherwise seen", labels=["process", "mode"]
        )
        for group, (u, s) in totals.items():
            cpu.add_metric([group, "user"], u / CLK_TCK)
            cpu.add_metric([group, "system"], s / CLK_TCK)
        yield cpu

        count = GaugeMetricFamily("proc_count", "Live processes in this group", labels=["process"])
        for group, n in counts.items():
            count.add_metric([group], n)
        yield count


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--listen-address", default="127.0.0.1")
    p.add_argument("--port", type=int, default=9843)
    args = p.parse_args()

    REGISTRY.register(ProcCpuCollector())
    start_http_server(args.port, addr=args.listen_address)
    while True:
        time.sleep(3600)


if __name__ == "__main__":
    main()

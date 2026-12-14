pragma Singleton

import QtQuick
import Quickshell
import qs

// System metrics from Prometheus (node_exporter, the asahi-gpu exporter for
// GPU, proc-cpu-exporter for per-process CPU), via its HTTP API: usually the
// local one; a central one works too with `metrics.instance` and
// `metrics.rateWindow` set (every query filtered to this host, rate windows
// wide enough for its scrape interval). Using Prometheus rather than reading /proc
// directly gets rates, history for sparklines, and the same expressions as
// the Grafana dashboards for free.
//
// Polls lightly (bar chip: CPU + power every 5 s) while the panel is closed,
// as often as the panel (1 s) while the chip is hovered (`watching`), and
// fully (every 1 s, history every 10 s) while the panel is open. 1 s matches
// the scrape interval the asahi telemetry setup uses; slower scrapes just
// repeat values. Anything a host
// doesn't export (no GPU exporter, no SMC sensors) comes back empty and the
// UI hides it.
Singleton {
    id: root

    readonly property string url: Config.prometheusUrl ?? ""
    readonly property string instance: Config.prometheusInstance ?? ""
    readonly property string window: Config.rateWindow ?? ""
    readonly property bool enabled: url !== ""
    readonly property bool detailed: UiState.panel === "metrics"
    // Set while the bar chip is hovered: someone's reading the numbers.
    property bool watching: false
    readonly property bool fast: detailed || watching
    property bool reachable: false

    // ---- Current values (NaN = not available on this host) -------------
    property real cpu: NaN
    property var clusters: [] // [{ name, util }]
    property real cpuFreq: NaN
    property real load1: NaN
    property real uptime: NaN
    property real memUsed: NaN
    property real memTotal: NaN
    property real swapUsed: NaN
    property real gpu: NaN
    property real gpuPower: NaN
    property real gpuFreq: NaN
    // How many processes the per-process lists fetch (and show expanded).
    readonly property int topN: 10
    property var gpuTop: [] // [{ process, util }], busiest first, ≤ topN
    property var cpuTop: [] // [{ process, util }], util as share of all CPUs
    property real sysPower: NaN
    property real batteryPower: NaN
    property real tempSoc: NaN
    property real tempNvme: NaN
    property real tempBattery: NaN
    property real fan: NaN
    property real netRx: NaN
    property real netTx: NaN
    property real diskUsed: NaN
    property real diskTotal: NaN
    property real diskRead: NaN
    property real diskWrite: NaN

    // ---- 10-minute history for sparklines --------------------------------
    property var history: ({
            cpu: [],
            mem: [],
            gpu: [],
            power: [],
            netRx: [],
            netTx: []
        })

    // ---- Queries ----------------------------------------------------------
    // The rate window: the configured one, else this query's built-in one.
    function w(builtin: string): string {
        return window !== "" ? window : builtin;
    }
    // Add instance="…" to every node_/asahi_/proc_ metric selector, bare or
    // with matchers. Function names and label values never start with those
    // prefixes, so nothing else is touched.
    function scoped(expr: string): string {
        if (instance === "")
            return expr;
        const m = `instance="${instance}"`;
        return expr.replace(/\b((?:node|asahi|proc)_[A-Za-z0-9_]+)(\{([^}]*)\})?/g, (_, name, braces, inner) => `${name}{${inner ? m + "," + inner : m}}`);
    }
    readonly property string smc: 'chip=~".*macsmc_hwmon"'
    readonly property string netDevs: 'device!~"lo|docker.*|br-.*|veth.*|virbr.*|tailscale.*|wg.*|tun.*"'
    readonly property string disks: 'device=~"nvme[0-9]+n[0-9]+|sd[a-z]+|vd[a-z]+|mmcblk[0-9]+"'
    // Busy = 1 - (idle + iowait). iowait is idle time the kernel attributes
    // to a task waiting on I/O, not work; counted as busy it made CPU read
    // 70%+ on a machine htop showed in single digits.
    function cpuBusyExpr(w: string, sel: string): string {
        return `1 - avg(sum by (cpu) (rate(node_cpu_seconds_total{mode=~"idle|iowait"${sel}}[${w}])))`;
    }
    function cpuExpr(w: string): string {
        return cpuBusyExpr(w, "");
    }
    function gpuExpr(w: string): string {
        // Busiest engine (render/compute), as a 0..1 share of wall time.
        return `clamp_max(max(sum by (engine) (rate(asahi_gpu_client_engine_seconds_total[${w}]))), 1)`;
    }
    readonly property string memExpr: "1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes"
    readonly property string powerExpr: `node_hwmon_power_watt{${smc}} * on(chip, sensor) group_left(label) node_hwmon_sensor_label{label="Total System Power"}`
    function netExpr(dir: string, w: string): string {
        return `sum(rate(node_network_${dir}_bytes_total{${netDevs}}[${w}]))`;
    }

    // ---- Formatting -------------------------------------------------------
    function pct(v: real): string {
        return isNaN(v) ? "–" : Math.round(v * 100) + "%";
    }
    function bytes(v: real): string {
        if (isNaN(v))
            return "–";
        const u = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (v >= 1000 && i < u.length - 1) {
            v /= 1000;
            i++;
        }
        return (v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)) + " " + u[i];
    }
    function rate(v: real): string {
        return isNaN(v) ? "–" : bytes(v) + "/s";
    }
    function hz(v: real): string {
        return isNaN(v) ? "–" : v >= 1e9 ? (v / 1e9).toFixed(2) + " GHz" : Math.round(v / 1e6) + " MHz";
    }
    function watts(v: real): string {
        return isNaN(v) ? "–" : Math.abs(v).toFixed(1) + " W";
    }
    function duration(sec: real): string {
        if (isNaN(sec) || sec <= 0)
            return "–";
        const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60);
        return d > 0 ? `${d}d ${h}h` : h > 0 ? `${h}h ${m}m` : `${m}m`;
    }

    // ---- HTTP -------------------------------------------------------------
    function get(path: string, params: var, cb: var) {
        params.query = scoped(params.query);
        const qs = Object.keys(params).map(k => k + "=" + encodeURIComponent(params[k])).join("&");
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (xhr.status !== 200) {
                root.reachable = false;
                return;
            }
            root.reachable = true;
            try {
                cb(JSON.parse(xhr.responseText).data.result);
            } catch (e) {}
        };
        xhr.open("GET", url + path + "?" + qs);
        xhr.send();
    }
    // Instant query → first sample's value (NaN if none).
    function one(expr: string, set: var) {
        get("/api/v1/query", {
            query: expr
        }, r => set(r.length ? parseFloat(r[0].value[1]) : NaN));
    }
    function many(expr: string, set: var) {
        get("/api/v1/query", {
            query: expr
        }, r => set(r));
    }
    function series(key: string, expr: string) {
        const end = Date.now() / 1000;
        get("/api/v1/query_range", {
            query: expr,
            start: end - 600,
            end: end,
            step: 10
        }, r => {
            const h = Object.assign({}, root.history);
            h[key] = r.length ? r[0].values.map(v => parseFloat(v[1])) : [];
            root.history = h;
        });
    }

    // One-off range query for other panels (e.g. the battery card's charge
    // history): cb(values[]) with `seconds` of history at `step`.
    function range(expr: string, seconds: int, step: int, cb: var) {
        if (!enabled)
            return;
        const end = Date.now() / 1000;
        get("/api/v1/query_range", {
            query: expr,
            start: end - seconds,
            end: end,
            step: step
        }, r => cb(r.length ? r[0].values.map(v => parseFloat(v[1])) : []));
    }

    function pollLight() {
        one(cpuExpr(w("10s")), v => root.cpu = v);
        one(powerExpr, v => root.sysPower = v);
        // Also for the control center's battery card: UPower only refreshes
        // the battery every 30 s.
        one('node_power_supply_power_watt{power_supply=~".*battery.*"}', v => root.batteryPower = v);
    }
    function pollFull() {
        pollLight();
        one("max(node_cpu_scaling_frequency_hertz)", v => root.cpuFreq = v);
        one("node_load1", v => root.load1 = v);
        one("time() - node_boot_time_seconds", v => root.uptime = v);
        one("node_memory_MemTotal_bytes", v => root.memTotal = v);
        one("node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes", v => root.memUsed = v);
        one("node_memory_SwapTotal_bytes - node_memory_SwapFree_bytes", v => root.swapUsed = v);
        one(gpuExpr(w("10s")), v => root.gpu = v);
        one("asahi_gpu_avg_power_watts", v => root.gpuPower = v);
        // The exporter publishes the current P-state and a P-state → Hz
        // table; resolve the frequency here rather than in PromQL.
        one("asahi_gpu_pstate * asahi_gpu_powered", ps => {
            if (isNaN(ps)) {
                root.gpuFreq = NaN;
                return;
            }
            one(`asahi_gpu_pstate_frequency_hertz{pstate="${Math.round(ps)}"}`, v => root.gpuFreq = v);
        });
        // Share of all CPUs, so it adds up toward the CPU card's total.
        many(`topk(${topN}, sum by (process) (rate(proc_cpu_seconds_total[${w("15s")}]))) / scalar(count(node_cpu_seconds_total{mode="idle"}))`, r => root.cpuTop = r.map(x => ({
                        process: x.metric.process ?? "?",
                        util: parseFloat(x.value[1])
                    })).filter(x => x.util > 0.001));
        many(`topk(${topN}, sum by (process) (rate(asahi_gpu_client_engine_seconds_total[${w("10s")}])) > 0.001)`, r => root.gpuTop = r.map(x => ({
                        process: x.metric.process ?? "?",
                        util: Math.min(1, parseFloat(x.value[1]))
                    })));
        one(`max(node_hwmon_temp_celsius{${smc}}) or max(node_hwmon_temp_celsius)`, v => root.tempSoc = v);
        one('max(node_hwmon_temp_celsius{chip=~"nvme.*"})', v => root.tempNvme = v);
        one('max(node_thermal_zone_temp{type=~".*battery.*"})', v => root.tempBattery = v);
        one("max(node_hwmon_fan_rpm)", v => root.fan = v);
        one(netExpr("receive", w("10s")), v => root.netRx = v);
        one(netExpr("transmit", w("10s")), v => root.netTx = v);
        one('node_filesystem_size_bytes{mountpoint="/"}', v => root.diskTotal = v);
        one('node_filesystem_size_bytes{mountpoint="/"} - node_filesystem_avail_bytes{mountpoint="/"}', v => root.diskUsed = v);
        one(`sum(rate(node_disk_read_bytes_total{${disks}}[${w("10s")}]))`, v => root.diskRead = v);
        one(`sum(rate(node_disk_written_bytes_total{${disks}}[${w("10s")}]))`, v => root.diskWrite = v);
        // Per-cluster CPU usage (e.g. Apple E/P cores) for the CPU card's
        // detail line, if the host defines clusters.
        const defs = Config.cpuClusters ?? [];
        if (defs.length) {
            // Start from the previous values so rows don't blank out while
            // this refresh's queries are still in flight.
            const prev = root.clusters;
            const out = defs.map((d, i) => ({
                        name: d.name,
                        util: prev[i]?.util ?? NaN
                    }));
            defs.forEach((d, i) => {
                one(cpuBusyExpr(w("10s"), `,cpu=~"${d.cpus}"`), v => {
                    out[i].util = v;
                    root.clusters = out.slice();
                });
            });
        }
    }
    function pollHistory() {
        series("cpu", cpuExpr(w("30s")));
        series("mem", memExpr);
        series("gpu", gpuExpr(w("30s")));
        series("power", powerExpr);
        series("netRx", netExpr("receive", w("30s")));
        series("netTx", netExpr("transmit", w("30s")));
    }

    onDetailedChanged: if (detailed && enabled) {
        pollFull();
        pollHistory();
    }
    // Refresh straight away rather than showing a value up to 5 s old.
    onWatchingChanged: if (watching && enabled && !detailed)
        pollLight()

    Timer {
        running: root.enabled
        repeat: true
        triggeredOnStart: true
        interval: root.fast ? 1000 : 5000
        onTriggered: root.detailed ? root.pollFull() : root.pollLight()
    }
    Timer {
        running: root.enabled && root.detailed
        repeat: true
        interval: 10000
        onTriggered: root.pollHistory()
    }
}

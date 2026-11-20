"""Ejecuta las plantillas de lectura con comandos simulados, sin SSH ni Docker real."""

import ast
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest


COMMANDS = Path(__file__).resolve().parents[1] / "app/Infrastructure/SSH/VPSRemoteCommands.m"


def objc_string(source: str) -> str:
    return "".join(ast.literal_eval(part) for part in re.findall(r'@("(?:\\.|[^"\\])*")', source))


def scripts() -> tuple[str, str]:
    source = COMMANDS.read_text(encoding="utf-8")
    metrics = objc_string(source.split("VPSMetricsScript =", 1)[1].split("VPSBuildActionScript", 1)[0])
    logs_function = source.split("NSString *VPSBuildLogsScript", 1)[1]
    logs = objc_string(logs_function.split("stringWithFormat:", 1)[1])
    return metrics, logs.replace("%@", "%s") % ("fixture-app", "VPSC_LOGS_FAILED")


class TransportTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.metrics, self.logs = scripts()
        self.metrics = self.metrics.replace("/proc/meminfo", "meminfo")
        self.metrics = self.metrics.replace("/proc/uptime", "uptime")
        self.metrics = self.metrics.replace("/proc/loadavg", "loadavg")
        (self.root / "meminfo").write_text("MemTotal: 16777216 kB\nMemAvailable: 4194304 kB\n")
        (self.root / "uptime").write_text("180.5 270.0\n")
        (self.root / "loadavg").write_text("2.12 1.94 0.71 2/223 600\n")
        self.stub("hostname", "echo fixture-vps")
        self.stub("df", "printf 'fs blocks used avail use mount\\n/test 67108864 65000000 1250000 98%% /\\n'")
        self.stub("docker", """
case "$1" in
    info) exit 0 ;;
    ps) printf 'VPSC1|container|fixture-app|Up 2 minutes (unhealthy)\n' ;;
esac
""")
        self.stub("systemctl", "printf 'test.service loaded failed failed Test\nsystemd-journald.service loaded active running Journal\n'")

    def stub(self, executable, body):
        path = self.root / executable
        path.write_text("#!/bin/sh\n" + body + "\n", encoding="utf-8")
        path.chmod(0o700)

    def run_script(self, script):
        environment = dict(os.environ)
        environment["PATH"] = str(self.root) + os.pathsep + environment["PATH"]
        return subprocess.run(
            ["sh", "-s"], input=script, text=True, capture_output=True,
            cwd=self.root, env=environment, timeout=5,
        )

    def test_reads_large_values_and_preserves_states(self):
        result = self.run_script(self.metrics)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("VPSC1|memory|12884901888|17179869184", result.stdout)
        self.assertIn("VPSC1|disk|66560000000|68719476736|98%", result.stdout)
        self.assertIn("VPSC1|load|2.12", result.stdout)
        self.assertIn("VPSC1|uptime|180", result.stdout)
        self.assertIn("VPSC1|container|fixture-app|Up 2 minutes (unhealthy)", result.stdout)
        self.assertIn("VPSC1|service|application|test.service|failed", result.stdout)
        self.assertIn("VPSC1|service|system|systemd-journald.service|active", result.stdout)

    def test_uses_available_memory_fallback_when_field_missing(self):
        (self.root / "meminfo").write_text(
            "MemTotal: 100000 kB\nMemFree: 20000 kB\nBuffers: 1000 kB\nCached: 4000 kB\n",
        )
        result = self.run_script(self.metrics)
        self.assertIn("VPSC1|memory|76800000|102400000", result.stdout)

    def test_caps_logs_and_distinguishes_errors(self):
        self.stub("docker", """
case "$1" in
    info) exit 0 ;;
    logs) yes fixture | head -n 9000; printf 'end-of-log\n' >&2 ;;
esac
""")
        result = self.run_script(self.logs)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(result.stdout.encode("utf-8")), 32768)
        self.assertTrue(result.stdout.endswith("end-of-log\n"))
        self.assertEqual(result.stderr, "")

        self.stub("docker", """
case "$1" in
    info) exit 0 ;;
    logs) printf 'fixture-error\n' >&2; exit 1 ;;
esac
""")
        result = self.run_script(self.logs)
        self.assertEqual(result.stderr.strip(), "VPSC_LOGS_FAILED")
        self.assertEqual(result.stdout.strip(), "fixture-error")


if __name__ == "__main__":
    unittest.main(verbosity=2)

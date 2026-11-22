import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from common import CALLS, RUN_TIMEOUT, measure_all, report

PACKAGE = Path(__file__).resolve().parents[3] / "encoding" / "java"
GUEST = Path(__file__).resolve().parent / "java_cost"
EXPORT = "java.base/jdk.internal.org.objectweb.asm=ALL-UNNAMED"


def tool(name):
    java_home = os.environ.get("JAVA_HOME")
    if java_home:
        candidate = Path(java_home) / "bin" / name
        if candidate.exists():
            return str(candidate)
    resolved = shutil.which(name)
    if resolved:
        return resolved
    raise SystemExit(f"{name} not found; set JAVA_HOME or add {name} to PATH")


def run_tool(command, cwd):
    process = subprocess.run(command, cwd=cwd, capture_output=True, text=True)
    if process.returncode != 0:
        raise SystemExit(f"{' '.join(command[:2])} failed:\n{process.stdout}{process.stderr}")
    return process.stdout


def build(directory):
    agent_classes = directory / "agent-classes"
    agent_classes.mkdir()
    sources = sorted(str(path) for path in (GUEST / "agent").glob("*.java"))
    run_tool([tool("javac"), "--add-exports", EXPORT, "-d", str(agent_classes), *sources], directory)
    manifest = directory / "manifest.txt"
    manifest.write_text("Premain-Class: quotientcost.Agent\nAdd-Exports: java.base/jdk.internal.org.objectweb.asm\n")
    agent = directory / "agent.jar"
    run_tool([tool("jar"), "cfm", str(agent), str(manifest), "-C", str(agent_classes), "."], directory)
    classes = directory / "classes"
    classes.mkdir()
    package_sources = sorted(str(path) for path in (PACKAGE / "src" / "main" / "java").rglob("*.java"))
    run_tool(
        [tool("javac"), "--release", "21", "-cp", str(agent), "-d", str(classes), *package_sources, str(GUEST / "JavaCost.java")],
        directory,
    )
    return agent, classes


def measure(agent, classes, operation, count):
    process = subprocess.run(
        [tool("java"), "-Xint", "-XX:+UseSerialGC", "--add-exports", EXPORT, f"-javaagent:{agent}", "-cp", f"{classes}{os.pathsep}{agent}", "JavaCost", operation, str(count), str(CALLS)],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
    )
    if process.returncode != 0:
        raise SystemExit(f"JavaCost {operation} {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["instructions"]


def main():
    with tempfile.TemporaryDirectory(prefix="encoding-java-cost-", dir=str(Path(__file__).resolve().parent)) as temporary:
        agent, classes = build(Path(temporary))
        results = measure_all(lambda operation, count: measure(agent, classes, operation, count), "java")
    report("java", "bytecode instructions per operation (instrumented classes)", results)


if __name__ == "__main__":
    main()

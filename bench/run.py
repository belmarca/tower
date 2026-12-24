#!/usr/bin/env python3
"""Compare programs in our language with equivalent C programs.

    bench/run.py                     measure everything, write bench/RESULTS.md
    bench/run.py fib sieve           only these programs (writes no files)
    bench/run.py -i c-O2,tower-c     only these implementations (likewise)
    bench/run.py --check             small sizes, compare outputs only

Implementations and programs are described in bench/bench.toml. The output of
the baseline (C -O2) is the reference for all others. The exit status is 1 if
an output differs or a program fails to build or run, or if an implementation
asked for with -i is missing; other missing implementations are skipped.
"""

import argparse
import json
import math
import os
import platform
import shlex
import shutil
import subprocess
import sys
import threading
import time
import tomllib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

BENCH = Path(__file__).resolve().parent
ROOT = BENCH.parent
BUILD = ROOT / "build" / "bench"
LAUNCH = BUILD / "launch"

OK = "ok"


# ---- Building and running ----------------------------------------------------

def expand(template, **values):
    """The words of a command template, with its placeholders filled in."""
    values.update(root=ROOT, bench=BENCH)
    return [word.format(**values) for word in shlex.split(template)]


def is_available(implementation):
    for need in implementation.get("requires", []):
        need = need.format(root=ROOT, bench=BENCH)
        if not (os.path.exists(need) if "/" in need else shutil.which(need)):
            return False
    return True


def source_path(name, program, implementation):
    language = implementation["language"]
    if language != "c":
        name = program.get("variant_of", name)
    return BENCH / f"{name}.{language}"


def failure(status, detail=""):
    return {"status": status, "detail": detail.strip()[-2000:]}


def build(name, program, key, implementation, timeout):
    """Build one program. Returns (result, run command or None)."""
    source = source_path(name, program, implementation)
    directory = BUILD / key
    directory.mkdir(parents=True, exist_ok=True)
    out = directory / name
    prelude = implementation.get("prelude")
    if prelude:
        combined = directory / f"{name}-with-prelude{source.suffix}"
        combined.write_text((BENCH / prelude).read_text() + "\n" + source.read_text())
        source = combined
    values = {"name": name, "src": source, "out": out}

    start = time.monotonic()
    for template in implementation.get("build", []):
        command = expand(template, **values)
        try:
            done = subprocess.run(command, cwd=ROOT, stdin=subprocess.DEVNULL,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  timeout=timeout)
        except subprocess.TimeoutExpired:
            return failure("build timeout", shlex.join(command)), None
        except OSError as error:
            return failure("build failed", str(error)), None
        if done.returncode:
            return failure("build failed", done.stdout.decode(errors="replace")), None
    result = {"status": OK}
    if implementation.get("build"):
        result["build_s"] = time.monotonic() - start
    if "artifact" in implementation:
        artifact = Path(expand(implementation["artifact"], **values)[0])
        if artifact.exists():
            result["size_bytes"] = artifact.stat().st_size
    return result, expand(implementation["run"], **values)


def build_launcher():
    BUILD.mkdir(parents=True, exist_ok=True)
    source = BENCH / "support" / "launch.c"
    subprocess.run(["gcc", "-O2", "-o", LAUNCH, source], check=True)


def run_once(command, cpu, timeout):
    """Run a command. Returns its measurements, with its output if it succeeded."""
    report = BUILD / f"launch.result.{threading.get_ident()}"      # several may run at once
    report.unlink(missing_ok=True)
    done = subprocess.run([LAUNCH, str(cpu), str(timeout), report, *command], cwd=ROOT,
                          stdin=subprocess.DEVNULL, capture_output=True)
    if done.returncode or not report.exists():
        return failure("crashed", "launch: " + done.stderr.decode(errors="replace"))
    status, timed_out, wall, user, system, rss = map(int, report.read_text().split())
    report.unlink()
    if timed_out:
        return failure("timeout", f"killed after {timeout} s")
    code = os.waitstatus_to_exitcode(status)
    if code:
        what = f"signal {-code}" if code < 0 else f"exit status {code}"
        return failure("crashed", what + "\n" + done.stderr.decode(errors="replace"))
    return {"status": OK, "output": done.stdout, "wall_s": wall / 1e9,
            "user_s": user / 1e6, "system_s": system / 1e6, "rss_kib": rss}


def measure(name, program, key, implementation, expected, options):
    """Build and run one program. Returns (result, output or None).

    `expected` is the output that is right, or None if this is the baseline."""
    result, command = build(name, program, key, implementation, options.timeout)
    if result["status"] != OK:
        return result, None
    if options.check:
        command.append(str(program["check"]))
    runs = []
    for _ in range(1 if options.check else options.runs):
        run = run_once(command, options.cpu, options.timeout)
        if run["status"] != OK:
            return run, None
        output = run.pop("output")
        if expected is None:
            expected = output
        if output != expected:
            return failure("wrong output", f"expected {expected[:300]!r}\n"
                                           f"got      {output[:300]!r}"), None
        runs.append(run)
    for field in ("wall_s", "user_s", "system_s", "rss_kib"):
        result[field] = min(run[field] for run in runs)
    return result, expected


# ---- Reporting ---------------------------------------------------------------

def geometric_mean(numbers):
    return math.exp(sum(map(math.log, numbers)) / len(numbers))


def ratios(results, programs, key, baseline, field):
    """Program -> how many times the baseline's `field` implementation `key` needs,
    for the programs that both of them ran."""
    found = {}
    for name in programs:
        ours, reference = results[name].get(key, {}), results[name].get(baseline, {})
        if field in ours and field in reference:
            found[name] = ours[field] / reference[field]
    return found


def table(headings, rows):
    lines = ["| " + " | ".join(headings) + " |",
             "|" + "|".join(["---"] + ["--:"] * (len(headings) - 1)) + "|"]
    lines += ["| " + " | ".join(row) + " |" for row in rows]
    return "\n".join(lines)


def cell(result, field, show):
    if result is None:
        return "–"
    if result["status"] != OK:
        return result["status"]
    return show(result[field]) if field in result else "–"


def results_table(config, results, programs, keys, field, show, with_ratio):
    baseline = config["baseline"]
    labels = [config["implementations"][key]["label"] for key in keys]
    ratio = {key: ratios(results, programs, key, baseline, field) for key in keys}
    rows = []
    for name in programs:
        row = [name]
        for key in keys:
            text = cell(results[name].get(key), field, show)
            if with_ratio and key != baseline and name in ratio[key]:
                text += f" ({ratio[key][name]:.2f}×)"
            row.append(text)
        rows.append(row)
    if with_ratio:
        counted = [n for n in programs if "variant_of" not in config["programs"][n]]
        row = ["**geometric mean of ratios**"]
        for key in keys:
            values = [ratio[key][n] for n in counted if n in ratio[key]]
            text = f"**{geometric_mean(values):.2f}×**" if values else "–"
            if values and len(values) < len(counted):
                text += f" ({len(values)} of {len(counted)})"
            row.append(text)
        rows.append(row)
    return table(["program"] + labels, rows)


def milliseconds(seconds):
    return f"{seconds * 1e3:.0f} ms"


def mebibytes(kib):
    return f"{kib / 1024:.1f}"


def markdown(config, results, programs, keys, environment):
    def section(field, show, with_ratio=False):
        return results_table(config, results, programs, keys, field, show, with_ratio)

    text = [
        "# Benchmark results", "",
        "Written by `bench/run.py`; see [README.md](README.md) for what the programs "
        "measure and for the caveats. " + environment["summary"], "",
        "## Wall time", "",
        "In parentheses: relative to the baseline, "
        f"{config['implementations'][config['baseline']]['label']}.", "",
        section("wall_s", milliseconds, True), "",
        "## User time", "", section("user_s", milliseconds), "",
        "## Peak resident memory (MiB)", "", section("rss_kib", mebibytes, True), "",
        "## Build time", "", section("build_s", milliseconds), "",
        "## Size of the program (KiB)", "",
        section("size_bytes", lambda n: f"{n / 1024:.0f}"), "",
    ]
    failures = [(name, key, results[name][key]) for name in programs for key in keys
                if results[name].get(key, {"status": OK})["status"] != OK]
    if failures:
        text += ["## Failures", ""]
        for name, key, result in failures:
            text += [f"{name}, {key}: {result['status']}", "",
                     "```", result["detail"], "```", ""]
    return "\n".join(text)


def first_line(*command):
    try:
        done = subprocess.run(command, capture_output=True, text=True, check=True)
        return done.stdout.strip().splitlines()[0]
    except (OSError, IndexError, subprocess.CalledProcessError):
        return "unknown"


def describe_environment(options):
    model = platform.processor() or platform.machine()
    try:
        for line in Path("/proc/cpuinfo").read_text().splitlines():
            if line.startswith("model name"):
                model = line.split(":", 1)[1].strip()
                break
    except OSError:
        pass
    environment = {
        "date": time.strftime("%Y-%m-%d %H:%M"),
        "commit": first_line("git", "-C", str(ROOT), "describe", "--always", "--dirty"),
        "cpu": model,
        "gcc": first_line("gcc", "--version"),
        "runs": options.runs,
        "load_average": round(os.getloadavg()[0], 2),
    }
    environment["summary"] = (
        f"{environment['date']}, commit {environment['commit']}, {environment['cpu']}, "
        f"{environment['gcc']}, best of {options.runs} runs, "
        f"load average at the start {environment['load_average']}.")
    return environment


def progress(name, key, result, check):
    text = result["status"]
    if text == OK and not check:
        text = (f"{result['wall_s'] * 1e3:8.0f} ms {result['rss_kib'] / 1024:8.1f} MiB")
    print(f"  {name:20} {key:14} {text}", flush=True)
    if result["status"] != OK:
        for line in result["detail"].splitlines()[-8:]:
            print("      " + line)


# ---- Command line ------------------------------------------------------------

def parse_arguments():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("programs", nargs="*", help="programs to run (default: all)")
    parser.add_argument("-i", "--implementations", metavar="A,B",
                        help="implementations to run (the baseline always is)")
    parser.add_argument("-n", "--runs", type=int, default=5, help="runs per program (default 5)")
    parser.add_argument("-t", "--timeout", type=int, default=120, help="seconds per run")
    parser.add_argument("--cpu", type=int, default=max(os.sched_getaffinity(0)),
                        help="CPU to run on (default: the last one)")
    parser.add_argument("--check", action="store_true",
                        help="small sizes, compare outputs only")
    parser.add_argument("--save", action="store_true",
                        help="write RESULTS.md and results.json for a partial run too")
    parser.add_argument("--list", action="store_true",
                        help="list programs and implementations")
    options = parser.parse_args()
    if options.runs < 1 or options.timeout < 1:
        parser.error("--runs and --timeout must be at least 1")
    return parser, options


def choose_implementations(parser, options, config):
    """The keys of the implementations to run, and of those that are missing."""
    known = config["implementations"]
    if options.implementations:
        asked = options.implementations.split(",")
        for key in asked:
            if key not in known:
                parser.error(f"unknown implementation {key}; see --list")
    else:
        default = "check" if options.check else "measure"
        asked = [key for key in known if known[key].get(default, True)]
    keys = [key for key in known if key in asked or key == config["baseline"]]
    missing = [key for key in keys if not is_available(known[key])]
    return [key for key in keys if key not in missing], missing


def main():
    parser, options = parse_arguments()
    config = tomllib.loads((BENCH / "bench.toml").read_text())
    if options.list:
        print("programs:       ", " ".join(config["programs"]))
        for key, implementation in config["implementations"].items():
            state = "" if is_available(implementation) else "   (missing)"
            print(f"implementation:  {key:14} {implementation['label']}{state}")
        return 0
    for name in options.programs:
        if name not in config["programs"]:
            parser.error(f"unknown program {name}; see --list")
    programs = [n for n in config["programs"] if not options.programs or n in options.programs]
    keys, missing = choose_implementations(parser, options, config)
    baseline = config["baseline"]
    if baseline in missing:
        parser.error(f"the baseline {baseline} is not available")
    for key in missing:
        print(f"missing: {key}")

    environment = describe_environment(options)
    build_launcher()
    results = {}
    failed = bool(options.implementations and missing)

    def run_program(name):
        """All implementations of one program. Returns whether all went well."""
        program = config["programs"][name]
        original = results.get(program.get("variant_of"), {})
        results[name] = {}
        expected = None
        good = True
        # The baseline goes first: its output is the reference.
        for key in sorted(keys, key=lambda k: k != baseline):
            implementation = config["implementations"][key]
            if key != baseline and expected is None:
                result = failure("no reference")
            elif implementation["language"] != "c" and key in original:
                results[name][key] = original[key]      # nothing new to run
                continue
            else:
                result, output = measure(name, program, key, implementation, expected, options)
                if key == baseline:
                    expected = output
            results[name][key] = result
            progress(name, key, result, options.check)
            good = good and result["status"] == OK
        return good

    # Measure one program at a time; when only checking outputs, several, with
    # variants after the programs whose results they reuse.
    workers = min(5, os.cpu_count() or 1) if options.check else 1
    variants = [n for n in programs if "variant_of" in config["programs"][n]]
    originals = [n for n in programs if n not in variants]
    for group in ([originals, variants] if options.check else [programs]):
        with ThreadPoolExecutor(workers) as pool:
            failed = not all(list(pool.map(run_program, group))) or failed

    if options.check:
        print("FAILED" if failed else "all outputs agree")
        return int(failed)

    print()
    print(results_table(config, results, programs, keys, "wall_s", milliseconds, True))
    partial = bool(options.programs or options.implementations)
    if options.save or not partial:
        (BENCH / "RESULTS.md").write_text(markdown(config, results, programs, keys, environment))
        (BENCH / "results.json").write_text(
            json.dumps({"environment": environment, "results": results}, indent=1) + "\n")
        print("\nwrote bench/RESULTS.md and bench/results.json")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())

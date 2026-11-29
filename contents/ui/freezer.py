"""Pause applications through systemd or process signals."""

import fcntl
import os
from pathlib import Path
import re
import subprocess
import sys


UNIT_NAME = re.compile(r"[A-Za-z0-9_.:@\\-]+\.(?:scope|service)")
INVOCATION_ID = re.compile(r"[0-9a-f]{32}")
BROWSER_IDS = {
    "firefox": {"firefox", "firefox-esr", "firefox_firefox"},
    "chromium": {"chromium", "chromium-browser", "chromium_chromium"},
    "chrome": {"chrome", "google-chrome", "google-chrome-stable"},
}


def systemctl(*args):
    result = subprocess.run(
        ["systemctl", "--user", "--no-pager", *args],
        capture_output=True, text=True, timeout=10,
    )
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or f"systemctl {args[0]} failed.")
    return result.stdout


def has_systemd_freezer():
    if not Path("/sys/fs/cgroup/cgroup.controllers").is_file():
        return False
    try:
        version = systemctl("show", "--property=Version", "--value").strip()
    except (OSError, RuntimeError, subprocess.TimeoutExpired):
        return False
    major = re.match(r"\d+", version)
    return bool(major and int(major[0]) >= 246)


def app_names(unit):
    if not UNIT_NAME.fullmatch(unit):
        return set()
    stem, kind = unit.rsplit(".", 1)
    if stem.startswith("app-"):
        app_id = stem.removeprefix("app-")
        if kind == "scope":
            # The literal final dash separates the scope's instance ID.
            app_id = app_id.rsplit("-", 1)[0] if "-" in app_id else app_id
        else:
            app_id = app_id.split("@", 1)[0]
        for launcher in ("flatpak-", "gnome-", "kde-", "plasma-", "dbus-"):
            if app_id.startswith(launcher):
                app_id = app_id.removeprefix(launcher)
                break
    elif stem.startswith("snap.") and kind == "scope":
        app_id = stem.split("-", 1)[0]
    else:
        return set()

    app_id = re.sub(r"\\x([0-9a-fA-F]{2})", lambda match: chr(int(match[1], 16)), app_id)
    app_id = app_id.casefold()
    names = {app_id, app_id.rsplit(".", 1)[-1]}
    for browser, aliases in BROWSER_IDS.items():
        if names & aliases:
            names.add(browser)
    return names


def unit_properties(units):
    if not units:
        return {}
    output = systemctl(
        "show", "--property=Id,ActiveState,ControlGroup,FreezerState,InvocationID",
        "--", *units,
    )
    properties = {}
    for block in output.strip().split("\n\n"):
        props = dict(line.split("=", 1) for line in block.splitlines() if "=" in line)
        if "Id" in props:
            properties[props["Id"]] = props
    return properties


def invocation(properties):
    value = properties.get("InvocationID", "")
    if INVOCATION_ID.fullmatch(value) and value != "0" * 32:
        return value
    return ""


def change_units(action, units, errors):
    if not units:
        return False
    try:
        systemctl(action, "--", *units)
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        # A batch may have partially completed. Leave the records for Unfreeze.
        errors.append(str(error))
        return False
    return True


def freeze(state_dir, selectors, own_group, errors):
    requested = {
        name.strip().casefold().removesuffix(".desktop"): name.strip()
        for name in selectors if name.strip()
    }
    if not requested:
        print("Choose apps to freeze in the widget settings.")
        return

    found = set()
    already_frozen = 0
    candidates = {}
    units = systemctl(
        "list-units", "--type=scope,service", "--state=active",
        "--plain", "--no-legend", "--full", "--", "app-*.scope", "app-*.service", "snap.*.scope",
    )
    for line in units.splitlines():
        if not line.strip():
            continue
        unit = line.split()[0]
        matches = requested.keys() & app_names(unit)
        if matches:
            candidates[unit] = matches

    properties = unit_properties(candidates)
    pending = []
    for unit, matches in candidates.items():
        props = properties.get(unit, {})
        group = props.get("ControlGroup", "")
        identity = invocation(props)
        if (props.get("ActiveState") != "active"
                or "/app.slice/" not in group
                or not group.endswith("/" + unit)
                or not identity
                or own_group == group
                or own_group.startswith(group + "/")):
            continue
        found.update(matches)
        freezer_state = props.get("FreezerState")
        if freezer_state in {"frozen", "frozen-by-parent"}:
            already_frozen += 1
            continue
        if freezer_state != "running":
            errors.append(f"{unit}: Freezer state is {freezer_state or 'unavailable'}.")
            continue
        try:
            # Record ownership first so an interrupted request can still be thawed.
            (state_dir / unit).write_text(identity)
            pending.append(unit)
        except OSError as error:
            errors.append(f"{unit}: {error}")

    if change_units("freeze", pending, errors):
        print(f"Frozen app units: {len(pending)}")
    if already_frozen:
        print(f"App units already frozen: {already_frozen}")
    missing = [label for name, label in requested.items() if name not in found]
    if missing:
        print("No dedicated running app unit for: " + ", ".join(missing))


def thaw_units(state_dir, errors):
    records = {record.name: record for record in sorted(state_dir.iterdir())
               if UNIT_NAME.fullmatch(record.name)}
    try:
        properties = unit_properties(records)
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        errors.append(str(error))
        return 0

    pending = []
    for unit, record in records.items():
        try:
            identity = record.read_text()
            props = properties.get(unit, {})
            if identity and identity == invocation(props):
                if props.get("FreezerState") not in {"running", "thawing", "frozen-by-parent", "freezing-by-parent"}:
                    pending.append(unit)
                    continue
            record.unlink()
        except OSError as error:
            errors.append(f"{unit}: {error}")

    if not change_units("thaw", pending, errors):
        return 0
    for unit in pending:
        try:
            records[unit].unlink()
        except OSError as error:
            errors.append(f"{unit}: {error}")
    return len(pending)


def procps(program, *args):
    result = subprocess.run(
        [program, "-u", str(os.getuid()), *args],
        capture_output=True, text=True, timeout=10,
    )
    if result.returncode > 1 or result.returncode < 0:
        raise RuntimeError(result.stderr.strip() or f"{program} failed.")
    return result.stdout if result.returncode == 0 else None


def process_status(pid):
    try:
        stat = Path(f"/proc/{pid}/stat").read_text(errors="replace")
    except (FileNotFoundError, ProcessLookupError, PermissionError):
        return None
    fields = stat.rsplit(") ", 1)[1].split()
    return fields[0], fields[19]  # State and start time, fields 3 and 22.


def boot_id():
    return Path("/proc/sys/kernel/random/boot_id").read_text().strip()


def freeze_processes(directory, selectors, errors):
    names = {name.strip().removesuffix(".desktop") for name in selectors if name.strip()}
    names.discard("")
    if not names:
        print("Choose apps to freeze in the widget settings.")
        return
    # Treat every name as a literal substring in pkill's POSIX ERE.
    pattern = "|".join(re.sub(r"([.\\^$*+?{}\[\]()|])", r"\\\1", name) for name in sorted(names))
    matches = procps("pgrep", "-A", "-i", "-f", "--", pattern)
    if not matches:
        print("No running matching processes to pause with pkill.")
        return
    current_boot = boot_id()
    directory.mkdir(mode=0o700, exist_ok=True)
    stopped = 0
    for pid in matches.split():
        status = process_status(pid)
        if status is None or status[0] in {"T", "t", "Z", "X", "x"}:
            continue
        # The record also serves as pkill's one-PID file.
        record = directory / f"{pid}.{status[1]}.{current_boot}"
        try:
            record.write_text(pid + "\n")
            if procps("pkill", "--signal", "STOP", "-F", str(record), "-i", "-f", "--", pattern) is None:
                record.unlink()
            else:
                stopped += 1
        except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
            errors.append(f"Process {pid}: {error}")
    if stopped:
        print(f"Paused processes with pkill: {stopped}")
    elif not errors:
        print("No running matching processes to pause with pkill.")


def thaw_processes(directory, errors):
    if not directory.is_dir():
        return 0
    current_boot = boot_id()
    resumed = 0
    for record in sorted(directory.iterdir()):
        pid, separator, identity = record.name.partition(".")
        if not (separator and pid.isdecimal()):
            continue
        try:
            status = process_status(pid)
            if status is not None and identity == f"{status[1]}.{current_boot}":
                if procps("pkill", "--signal", "CONT", "-F", str(record)) is None:
                    if process_status(pid) == status:
                        raise RuntimeError("Could not resume this process.")
                else:
                    resumed += 1
            record.unlink()
        except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
            errors.append(f"Process {pid}: {error}")
    return resumed


def main(action, selectors):
    state_home = os.environ.get("XDG_RUNTIME_DIR") or os.environ.get("XDG_STATE_HOME")
    state_dir = (Path(state_home) if state_home else Path.home() / ".local/state") / "freeze-apps-kde"
    state_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    process_dir = state_dir / "processes"
    errors = []
    with (state_dir / "lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise RuntimeError("Another freeze or unfreeze is in progress.") from None
        if action == "freeze":
            own_group = next(
                (line[3:] for line in Path("/proc/self/cgroup").read_text().splitlines() if line.startswith("0::")),
                "",
            )
            if own_group and has_systemd_freezer():
                freeze(state_dir, selectors, own_group, errors)
            else:
                freeze_processes(process_dir, selectors, errors)
        else:
            thawed = thaw_units(state_dir, errors)
            resumed = thaw_processes(process_dir, errors)
            if thawed:
                print(f"Unfrozen app units: {thawed}")
            if resumed:
                print(f"Resumed processes with pkill: {resumed}")
            if not (thawed or resumed or errors):
                print("No apps to unfreeze.")
    for error in errors:
        print(error, file=sys.stderr)
    return bool(errors)


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in {"freeze", "thaw"}:
        sys.exit("Usage: freezer.py freeze APP [APP ...] | thaw")
    try:
        sys.exit(main(sys.argv[1], sys.argv[2:]))
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(str(error))

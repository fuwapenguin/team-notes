// Runs `firebase emulators:exec` and clears a leaked emulator before and after.
//
// On Windows the CLI can exit while the Java Firestore emulator keeps its port; the next run then fails on
// "port taken". Only a process that is recognisably a Firebase emulator is killed; anything else on the port
// is reported and the run refused. On Linux and macOS there is normally nothing to clear.

import {execFileSync, spawnSync} from "node:child_process";
import {readFileSync} from "node:fs";
import {dirname, join} from "node:path";
import {fileURLToPath} from "node:url";

const IS_WINDOWS = process.platform === "win32";
const BACKEND_ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const EMULATOR_MARKERS = ["firebase/emulators", "firebase\\emulators", "cloud-firestore-emulator"];

function tryRun(fn) {
  try {
    return fn();
  } catch {
    return null;
  }
}

function portsFor(emulators) {
  const config = JSON.parse(readFileSync(join(BACKEND_ROOT, "firebase.json"), "utf8"));
  return emulators.map((name) => ({name, port: config.emulators?.[name]?.port})).filter((entry) => typeof entry.port === "number");
}

function listenerOn(port) {
  if (IS_WINDOWS) {
    const out = tryRun(() => execFileSync("netstat", ["-ano", "-p", "tcp"], {encoding: "utf8"}));
    for (const line of (out ?? "").split(/\r?\n/)) {
      const columns = line.trim().split(/\s+/);
      if (!line.includes("LISTENING") || !(columns[1] ?? "").endsWith(`:${port}`)) continue;
      const pid = Number(columns[columns.length - 1]);
      if (Number.isInteger(pid) && pid > 0) return pid;
    }
    return null;
  }
  const out = tryRun(() => execFileSync("lsof", ["-nP", `-iTCP:${port}`, "-sTCP:LISTEN", "-t"], {encoding: "utf8"}));
  const pid = Number((out ?? "").split(/\r?\n/)[0]);
  return Number.isInteger(pid) && pid > 0 ? pid : null;
}

function commandLineOf(pid) {
  if (IS_WINDOWS) {
    const script = `Get-CimInstance Win32_Process -Filter "ProcessId=${pid}" | Select-Object -ExpandProperty CommandLine`;
    return tryRun(() => execFileSync("powershell", ["-NoProfile", "-NonInteractive", "-Command", script], {encoding: "utf8"}).trim());
  }
  return tryRun(() => execFileSync("ps", ["-p", String(pid), "-o", "command="], {encoding: "utf8"}).trim());
}

function kill(pid) {
  try {
    if (IS_WINDOWS) execFileSync("taskkill", ["/PID", String(pid), "/F", "/T"], {stdio: "ignore"});
    else process.kill(pid, "SIGKILL");
    return true;
  } catch {
    return false;
  }
}

function clearPorts(ports, when) {
  let clear = true;
  for (const {name, port} of ports) {
    const pid = listenerOn(port);
    if (pid === null) continue;
    const commandLine = commandLineOf(pid);
    if (commandLine !== null && EMULATOR_MARKERS.some((marker) => commandLine.includes(marker))) {
      const killed = kill(pid);
      console.log(`[emul] ${when}: stopped leaked ${name} emulator on port ${port} (pid ${pid})${killed ? "" : ", kill FAILED"}`);
      clear &&= killed;
      continue;
    }
    console.error(`[emul] port ${port} (${name}) is held by pid ${pid}, which is not a Firebase emulator; leaving it alone.`);
    clear = false;
  }
  return clear;
}

const [project, only, ...inner] = process.argv.slice(2);
if (project === undefined || only === undefined || inner.length === 0) {
  console.error("usage: node scripts/emul_exec.mjs <projectId> <emulator,emulator> <command...>");
  process.exit(2);
}

const ports = portsFor(only.split(","));
if (!clearPorts(ports, "before")) {
  console.error("[emul] refusing to start: free the port above, then run again.");
  process.exit(1);
}

const run = spawnSync(`firebase emulators:exec --only ${only} --project ${project} "${inner.join(" ")}"`, {
  stdio: "inherit",
  shell: true,
  cwd: process.cwd(),
});

clearPorts(ports, "after");

process.exit(run.status ?? 1);

#!/usr/bin/env bun
/**
 * Read-only runtime smoke test for Bun on Android/Termux.
 * Creates one temporary C source file and removes it on exit.
 */
import { cc, dlopen } from "bun:ffi";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

let failures = 0;
const pass = (name: string, detail = "") => console.log(`[PASS] ${name}${detail ? `: ${detail}` : ""}`);
const fail = (name: string, error: unknown) => {
  failures++;
  console.error(`[FAIL] ${name}: ${error instanceof Error ? error.message : String(error)}`);
};

console.log("Freebuff Termux runtime smoke test");
console.log("==================================");
console.log(`Bun: ${Bun.version}`);
console.log(`Platform: ${process.platform} / ${process.arch}`);
console.log(`PREFIX: ${process.env.PREFIX ?? "(not set)"}`);

try {
  const libc = dlopen("libc.so", {
    getpid: { args: [], returns: "i32" },
  });
  const pid = libc.symbols.getpid();
  libc.close();
  if (!Number.isInteger(pid) || pid <= 0) throw new Error(`unexpected PID: ${pid}`);
  pass("Bionic dlopen + symbol call", `getpid() = ${pid}`);
} catch (error) {
  fail("Bionic dlopen + symbol call", error);
}

let tempDir: string | undefined;
try {
  tempDir = await mkdtemp(join(tmpdir(), "freebuff-ffi-"));
  const sourcePath = join(tempDir, "probe.c");
  await writeFile(sourcePath, "int freebuff_add(int a, int b) { return a + b; }\n");

  const compiled = cc({
    source: sourcePath,
    symbols: {
      freebuff_add: { args: ["i32", "i32"], returns: "i32" },
    },
  });
  try {
    const value = compiled.symbols.freebuff_add(19, 23);
    if (value !== 42) throw new Error(`expected 42, got ${value}`);
    pass("TinyCC compile + FFI call", "19 + 23 = 42");
  } finally {
    compiled.close();
  }
} catch (error) {
  fail("TinyCC compile + FFI call", error);
} finally {
  if (tempDir) await rm(tempDir, { recursive: true, force: true });
}

try {
  const child = Bun.spawnSync(["sh", "-c", "printf spawn-ok"]);
  const stdout = child.stdout.toString().trim();
  if (child.exitCode !== 0 || stdout !== "spawn-ok") {
    throw new Error(`exit=${child.exitCode}, stdout=${JSON.stringify(stdout)}`);
  }
  pass("Child process spawn", stdout);
} catch (error) {
  fail("Child process spawn", error);
}

try {
  const response = await fetch("https://registry.npmjs.org/bun", { signal: AbortSignal.timeout(10000) });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  pass("HTTPS + DNS", `registry.npmjs.org returned HTTP ${response.status}`);
} catch (error) {
  console.warn(`[WARN] HTTPS + DNS: ${error instanceof Error ? error.message : String(error)}`);
  console.warn("[WARN] This may be the known Android DNS resolver issue; it is not an FFI failure.");
}

console.log("");
console.log(failures === 0 ? "Runtime smoke test passed." : `Runtime smoke test failed: ${failures} failure(s).`);
process.exitCode = failures === 0 ? 0 : 1;

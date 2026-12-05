#!/usr/bin/env node
/**
 * Thin Node.js CLI runner for the ErgoViz Core WASM binary.
 *
 * Usage:
 *   node hosts/js/cli.mjs --wasm <path> [--config <path>] [--expand-all] [--flags <int>]
 *   node hosts/js/cli.mjs --version
 *
 * Reads raw bytes from stdin, invokes compileRawBytesWithInstance (or
 * compileRawBytesWithConfig when --config is provided), writes exact output
 * payload bytes to stdout, and exits with:
 *   0 - Compilation succeeded (UTF-8 HTML5 on stdout)
 *   1 - Compilation or ABI validation error (UTF-8 JSON diagnostics on stdout)
 *   2 - CLI usage or host runtime error (message on stderr)
 *
 * --version reads the single source of truth from root moon.mod (ADR-000010).
 */

import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

import {
  FLAG_EXPAND_ALL,
  compileRawBytesWithConfig,
  compileRawBytesWithInstance,
  loadErgoViz,
} from "./ergoviz-wasm.mjs";

const USAGE =
  "Usage: node hosts/js/cli.mjs --wasm <path> [--config <path>] [--expand-all] [--flags <int>]\n" +
  "       node hosts/js/cli.mjs --version\n";

const MIN_I32 = -0x80000000;
const MAX_U32 = 0xffffffff;
const DECIMAL_INT_RE = /^[+-]?\d+$/;
const MOON_MOD_VERSION_RE = /^version\s*=\s*"([^"]+)"\s*$/m;

function readPackageVersion() {
  const moonModPath = join(
    dirname(fileURLToPath(import.meta.url)),
    "..",
    "..",
    "moon.mod",
  );
  const text = readFileSync(moonModPath, "utf8");
  const match = text.match(MOON_MOD_VERSION_RE);
  if (!match) {
    throw new Error(`no version field found in ${moonModPath}`);
  }
  return match[1];
}

function parseFlagsInt(raw) {
  if (!DECIMAL_INT_RE.test(raw)) {
    throw new Error(`Invalid integer for --flags: "${raw}"`);
  }
  const value = Number(raw);
  if (!Number.isInteger(value) || value < MIN_I32 || value > MAX_U32) {
    throw new Error(
      `--flags value out of 32-bit range [${MIN_I32}, ${MAX_U32}]: "${raw}"`,
    );
  }
  return value;
}

function parseArgs(argv) {
  let wasmPath = null;
  let configPath = null;
  let expandAll = false;
  let flags = null;
  let showHelp = false;
  let showVersion = false;

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "-h" || arg === "--help") {
      showHelp = true;
    } else if (arg === "-V" || arg === "--version") {
      showVersion = true;
    } else if (arg === "--wasm") {
      if (i + 1 >= argv.length) {
        throw new Error("Missing value for --wasm");
      }
      wasmPath = argv[++i];
    } else if (arg.startsWith("--wasm=")) {
      wasmPath = arg.slice("--wasm=".length);
    } else if (arg === "--config") {
      if (i + 1 >= argv.length) {
        throw new Error("Missing value for --config");
      }
      configPath = argv[++i];
      if (!configPath) {
        throw new Error("Empty value for --config");
      }
    } else if (arg.startsWith("--config=")) {
      configPath = arg.slice("--config=".length);
      if (!configPath) {
        throw new Error("Empty value for --config");
      }
    } else if (arg === "--expand-all") {
      expandAll = true;
    } else if (arg === "--flags") {
      if (i + 1 >= argv.length) {
        throw new Error("Missing value for --flags");
      }
      flags = parseFlagsInt(argv[++i]);
    } else if (arg.startsWith("--flags=")) {
      flags = parseFlagsInt(arg.slice("--flags=".length));
    } else {
      throw new Error(`Unknown argument: "${arg}"`);
    }
  }

  if (showHelp) {
    return {
      showHelp: true,
      showVersion: false,
      wasmPath: null,
      configPath: null,
      flagBits: 0,
    };
  }

  if (showVersion) {
    return {
      showHelp: false,
      showVersion: true,
      wasmPath: null,
      configPath: null,
      flagBits: 0,
    };
  }

  if (!wasmPath) {
    throw new Error("Missing required argument: --wasm <path>");
  }

  let flagBits = flags === null ? 0 : flags;
  if (expandAll) {
    flagBits = (flagBits | FLAG_EXPAND_ALL) | 0;
  }

  return {
    showHelp: false,
    showVersion: false,
    wasmPath,
    configPath,
    flagBits,
  };
}

async function readAllStdin() {
  const chunks = [];
  for await (const chunk of process.stdin) {
    chunks.push(typeof chunk === "string" ? Buffer.from(chunk) : chunk);
  }
  return Buffer.concat(chunks);
}

function writeAllStdout(bytes) {
  if (bytes.byteLength === 0) {
    return Promise.resolve();
  }
  return new Promise((resolve, reject) => {
    process.stdout.write(bytes, (err) => {
      if (err) {
        reject(err);
      } else {
        resolve();
      }
    });
  });
}

async function main() {
  let parsed;
  try {
    parsed = parseArgs(process.argv.slice(2));
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n${USAGE}`);
    process.exitCode = 2;
    return;
  }

  if (parsed.showHelp) {
    process.stdout.write(USAGE);
    process.exitCode = 0;
    return;
  }

  if (parsed.showVersion) {
    try {
      process.stdout.write(`ergoviz ${readPackageVersion()}\n`);
      process.exitCode = 0;
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      process.stderr.write(`Error: ${message}\n`);
      process.exitCode = 2;
    }
    return;
  }

  try {
    const wasmBytes = readFileSync(parsed.wasmPath);
    let configBytes = null;
    if (parsed.configPath !== null) {
      try {
        configBytes = readFileSync(parsed.configPath);
      } catch (err) {
        const detail = err instanceof Error ? err.message : String(err);
        throw new Error(
          `Failed to read --config file "${parsed.configPath}": ${detail}`,
        );
      }
    }
    const ergoviz = await loadErgoViz(wasmBytes);
    const inputBytes = await readAllStdin();
    const result =
      configBytes !== null
        ? compileRawBytesWithConfig(
            ergoviz,
            inputBytes,
            configBytes,
            parsed.flagBits,
          )
        : compileRawBytesWithInstance(ergoviz, inputBytes, parsed.flagBits);
    await writeAllStdout(result.rawBytes);
    process.exitCode = result.status;
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    process.stderr.write(`Error: ${message}\n`);
    process.exitCode = 2;
  }
}

await main();

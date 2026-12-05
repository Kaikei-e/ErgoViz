/**
 * Zero-dependency ESM wrapper for the ErgoViz Core WASM UTF-8 linear-memory ABI.
 *
 * Contract:
 *   - ADR-000005: linear-memory Core WASM target, zero host imports, UTF-8 boundary.
 *   - ADR-000007: exports (memory, alloc, dealloc, compile_utf8), 8-byte LE header
 *     envelope [status: u32, payload_len: u32, payload: utf8], and flags bitmask.
 *   - ADR-000008: 5th export compile_utf8_with_config(doc_ptr, doc_len, cfg_ptr,
 *     cfg_len, flags) for optional docdag.yaml schema injection.
 */

export const FLAG_EXPAND_ALL = 1;

const HEADER_BYTES = 8;
const MAX_WASM_I32_LEN = 0x7fffffff;
const MIN_I32 = -0x80000000;
const MAX_U32 = 0xffffffff;

const REQUIRED_EXPORTS = Object.freeze([
  ["memory", "memory"],
  ["alloc", "function"],
  ["dealloc", "function"],
  ["compile_utf8", "function"],
  ["compile_utf8_with_config", "function"],
]);

/**
 * Validate that a compiled WebAssembly.Module declares zero host imports
 * and provides all required ErgoViz ABI exports.
 *
 * @param {WebAssembly.Module} mod
 */
function validateModule(mod) {
  if (!(mod instanceof WebAssembly.Module)) {
    throw new TypeError("Expected a WebAssembly.Module");
  }

  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) {
    const names = imports.map((imp) => `${imp.module}.${imp.name}`).join(", ");
    throw new Error(
      `ErgoViz WASM module must declare zero host imports, found ${imports.length}: ${names}`,
    );
  }

  const exportKinds = new Map(
    WebAssembly.Module.exports(mod).map((exp) => [exp.name, exp.kind]),
  );
  for (const [name, expectedKind] of REQUIRED_EXPORTS) {
    const actualKind = exportKinds.get(name);
    if (actualKind === undefined) {
      throw new Error(`ErgoViz WASM module is missing required export "${name}"`);
    }
    if (actualKind !== expectedKind) {
      throw new Error(
        `ErgoViz WASM export "${name}" must have kind "${expectedKind}", got "${actualKind}"`,
      );
    }
  }
}

/**
 * Extract and validate required ABI exports from a WebAssembly.Instance
 * or a handle object returned by loadErgoViz().
 *
 * @param {WebAssembly.Instance | { instance: WebAssembly.Instance }} instanceOrHandle
 */
function extractExports(instanceOrHandle) {
  const instance =
    instanceOrHandle &&
    typeof instanceOrHandle === "object" &&
    !(instanceOrHandle instanceof WebAssembly.Instance) &&
    instanceOrHandle.instance instanceof WebAssembly.Instance
      ? instanceOrHandle.instance
      : instanceOrHandle;

  if (!instance || typeof instance !== "object" || !instance.exports) {
    throw new TypeError("Expected a WebAssembly.Instance or ErgoViz handle");
  }

  const { memory, alloc, dealloc, compile_utf8, compile_utf8_with_config } =
    instance.exports;
  if (!(memory instanceof WebAssembly.Memory)) {
    throw new Error('ErgoViz WASM export "memory" must be a WebAssembly.Memory');
  }
  if (typeof alloc !== "function") {
    throw new Error('ErgoViz WASM export "alloc" must be a function');
  }
  if (typeof dealloc !== "function") {
    throw new Error('ErgoViz WASM export "dealloc" must be a function');
  }
  if (typeof compile_utf8 !== "function") {
    throw new Error('ErgoViz WASM export "compile_utf8" must be a function');
  }
  if (typeof compile_utf8_with_config !== "function") {
    throw new Error(
      'ErgoViz WASM export "compile_utf8_with_config" must be a function',
    );
  }

  return { memory, alloc, dealloc, compile_utf8, compile_utf8_with_config };
}

/**
 * Validate a 32-bit flag integer (signed or unsigned) and convert to i32.
 *
 * @param {number} flagBits
 * @returns {number}
 */
function normalizeFlagsI32(flagBits) {
  if (
    typeof flagBits !== "number" ||
    !Number.isInteger(flagBits) ||
    flagBits < MIN_I32 ||
    flagBits > MAX_U32
  ) {
    throw new RangeError(
      `flags must be a 32-bit integer in [${MIN_I32}, ${MAX_U32}], got ${String(flagBits)}`,
    );
  }
  return flagBits | 0;
}

/**
 * Normalize raw byte input into a Uint8Array view.
 *
 * @param {Uint8Array | ArrayBufferView} rawInput
 * @param {string} [label="rawInputUint8Array"]
 * @returns {Uint8Array}
 */
function normalizeInputBytes(rawInput, label = "rawInputUint8Array") {
  if (rawInput instanceof Uint8Array) {
    return rawInput;
  }
  if (ArrayBuffer.isView(rawInput)) {
    return new Uint8Array(
      rawInput.buffer,
      rawInput.byteOffset,
      rawInput.byteLength,
    );
  }
  throw new TypeError(`${label} must be a Uint8Array`);
}

/**
 * Validate and copy an 8-byte LE envelope payload out of WASM linear memory.
 *
 * @param {WebAssembly.Memory} memory
 * @param {number} outPtr
 * @param {string} fnName
 * @returns {{ status: number, payloadBytes: Uint8Array, outAllocLen: number }}
 */
function readEnvelopePayload(memory, outPtr, fnName) {
  const outBuf = memory.buffer;
  if (outPtr + HEADER_BYTES > outBuf.byteLength) {
    throw new RangeError(
      `WASM ${fnName} returned out-of-bounds envelope header at ${outPtr} for memory size ${outBuf.byteLength}`,
    );
  }

  const view = new DataView(outBuf);
  const status = view.getUint32(outPtr, true);
  const payloadLen = view.getUint32(outPtr + 4, true);
  const totalLen = HEADER_BYTES + payloadLen;

  if (outPtr + totalLen > outBuf.byteLength) {
    throw new RangeError(
      `WASM ${fnName} returned out-of-bounds payload [${outPtr + HEADER_BYTES}, ${outPtr + totalLen}) for memory size ${outBuf.byteLength}`,
    );
  }

  // Copy payload bytes out of linear memory before dealloc releases the buffer.
  const payloadBytes = new Uint8Array(
    outBuf,
    outPtr + HEADER_BYTES,
    payloadLen,
  ).slice();

  return { status, payloadBytes, outAllocLen: totalLen };
}

/**
 * Decode an ErgoViz response envelope payload copied out of WASM linear memory.
 *
 * @param {number} status
 * @param {Uint8Array} payloadBytes
 */
function decodeEnvelope(status, payloadBytes) {
  const text = new TextDecoder("utf-8", { fatal: true }).decode(payloadBytes);
  if (status === 0) {
    return {
      ok: true,
      status: 0,
      html: text,
      rawBytes: payloadBytes,
    };
  }
  if (status === 1) {
    const diagnostics = JSON.parse(text);
    if (!Array.isArray(diagnostics)) {
      throw new Error("ErgoViz diagnostics payload must be a JSON array");
    }
    return {
      ok: false,
      status: 1,
      diagnostics,
      rawText: text,
      rawBytes: payloadBytes,
    };
  }
  throw new Error(`Unexpected ErgoViz envelope status: ${status}`);
}

/**
 * Wrap a validated module and instance into an immutable ErgoViz handle.
 *
 * @param {WebAssembly.Module} mod
 * @param {WebAssembly.Instance} instance
 */
function createHandle(mod, instance) {
  return Object.freeze({
    module: mod,
    instance,
    exports: instance.exports,
    compile(markdownText, options = {}) {
      return compileWithInstance(instance, markdownText, options);
    },
    compileRawBytes(rawInputUint8Array, flagBits = 0) {
      return compileRawBytesWithInstance(instance, rawInputUint8Array, flagBits);
    },
    compileRawBytesWithConfig(rawDocBytes, rawCfgBytes, flagBits = 0) {
      return compileRawBytesWithConfig(
        instance,
        rawDocBytes,
        rawCfgBytes,
        flagBits,
      );
    },
  });
}

/**
 * Load, validate, and instantiate an ErgoViz Core WASM binary with zero host imports.
 *
 * @param {Uint8Array | ArrayBuffer | WebAssembly.Module | Response} wasmSource
 */
export async function loadErgoViz(wasmSource) {
  if (wasmSource instanceof WebAssembly.Module) {
    validateModule(wasmSource);
    const instance = await WebAssembly.instantiate(wasmSource, {});
    extractExports(instance);
    return createHandle(wasmSource, instance);
  }

  if (typeof Response !== "undefined" && wasmSource instanceof Response) {
    if (!wasmSource.ok) {
      throw new Error(
        `Failed to load ErgoViz WASM response: HTTP ${wasmSource.status}`,
      );
    }
    if (wasmSource.bodyUsed) {
      throw new Error("ErgoViz WASM Response body has already been consumed");
    }

    let mod = null;
    if (typeof WebAssembly.compileStreaming === "function") {
      const cloned = wasmSource.clone();
      try {
        mod = await WebAssembly.compileStreaming(cloned);
      } catch {
        // Fall back to arrayBuffer() when streaming compilation rejects a
        // non-application/wasm response MIME type or unsupported stream.
        if (cloned.body && typeof cloned.body.cancel === "function") {
          cloned.body.cancel().catch(() => {});
        }
        mod = null;
      }
      if (mod !== null) {
        if (wasmSource.body && typeof wasmSource.body.cancel === "function") {
          wasmSource.body.cancel().catch(() => {});
        }
      }
    }

    if (mod === null) {
      const buffer = await wasmSource.arrayBuffer();
      mod = await WebAssembly.compile(buffer);
    }

    validateModule(mod);
    const instance = await WebAssembly.instantiate(mod, {});
    extractExports(instance);
    return createHandle(mod, instance);
  }

  let bytes;
  if (wasmSource instanceof ArrayBuffer) {
    bytes = new Uint8Array(wasmSource);
  } else if (ArrayBuffer.isView(wasmSource)) {
    bytes = new Uint8Array(
      wasmSource.buffer,
      wasmSource.byteOffset,
      wasmSource.byteLength,
    );
  } else {
    throw new TypeError(
      "Unsupported wasmSource: expected Uint8Array, ArrayBuffer, WebAssembly.Module, or Response",
    );
  }

  const mod = await WebAssembly.compile(bytes);
  validateModule(mod);
  const instance = await WebAssembly.instantiate(mod, {});
  extractExports(instance);
  return createHandle(mod, instance);
}

/**
 * Compile raw input bytes directly through the Core WASM ABI.
 *
 * Useful for batch CLI runners and dual-host tests exercising invalid UTF-8
 * inputs or arbitrary flag bitmasks.
 *
 * @param {WebAssembly.Instance | { instance: WebAssembly.Instance }} instance
 * @param {Uint8Array} rawInputUint8Array
 * @param {number} [flagBits=0]
 */
export function compileRawBytesWithInstance(
  instance,
  rawInputUint8Array,
  flagBits = 0,
) {
  const { memory, alloc, dealloc, compile_utf8 } = extractExports(instance);
  const inBytes = normalizeInputBytes(rawInputUint8Array);
  const flagsI32 = normalizeFlagsI32(flagBits);
  const inLen = inBytes.byteLength;

  if (inLen > MAX_WASM_I32_LEN) {
    throw new RangeError(`Input byte length ${inLen} exceeds wasm32 i32 limit`);
  }

  let inPtr = null;
  let outPtr = null;
  let outAllocLen = 0;

  try {
    inPtr = alloc(inLen | 0) >>> 0;
    if (inLen > 0) {
      const inBuf = memory.buffer;
      if (inPtr + inLen > inBuf.byteLength) {
        throw new RangeError(
          `WASM alloc returned out-of-bounds input buffer [${inPtr}, ${inPtr + inLen}) for memory size ${inBuf.byteLength}`,
        );
      }
      new Uint8Array(inBuf, inPtr, inLen).set(inBytes);
    }

    outPtr = compile_utf8(inPtr | 0, inLen | 0, flagsI32) >>> 0;

    // Re-read memory.buffer after compile_utf8 because memory.grow detaches previous views.
    const envelope = readEnvelopePayload(memory, outPtr, "compile_utf8");
    outAllocLen = envelope.outAllocLen;

    return decodeEnvelope(envelope.status, envelope.payloadBytes);
  } finally {
    if (outPtr !== null && outAllocLen > 0) {
      dealloc(outPtr | 0, outAllocLen | 0);
    }
    if (inPtr !== null) {
      dealloc(inPtr | 0, inLen | 0);
    }
  }
}

/**
 * Compile raw document and docdag.yaml config bytes through compile_utf8_with_config.
 *
 * When rawCfgBytes is empty (length 0), the WASM module falls back to default Profile A.
 *
 * @param {WebAssembly.Instance | { instance: WebAssembly.Instance }} instance
 * @param {Uint8Array} rawDocBytes
 * @param {Uint8Array} rawCfgBytes
 * @param {number} [flagBits=0]
 */
export function compileRawBytesWithConfig(
  instance,
  rawDocBytes,
  rawCfgBytes,
  flagBits = 0,
) {
  const { memory, alloc, dealloc, compile_utf8_with_config } =
    extractExports(instance);
  const docBytes = normalizeInputBytes(rawDocBytes, "rawDocBytes");
  const cfgBytes = normalizeInputBytes(rawCfgBytes, "rawCfgBytes");
  const flagsI32 = normalizeFlagsI32(flagBits);
  const docLen = docBytes.byteLength;
  const cfgLen = cfgBytes.byteLength;

  if (docLen > MAX_WASM_I32_LEN) {
    throw new RangeError(
      `Document byte length ${docLen} exceeds wasm32 i32 limit`,
    );
  }
  if (cfgLen > MAX_WASM_I32_LEN) {
    throw new RangeError(
      `Config byte length ${cfgLen} exceeds wasm32 i32 limit`,
    );
  }

  let docPtr = null;
  let cfgPtr = null;
  let outPtr = null;
  let outAllocLen = 0;

  try {
    docPtr = alloc(docLen | 0) >>> 0;
    if (docLen > 0) {
      // Refresh memory.buffer before writing docBytes in case alloc grew memory.
      const docBuf = memory.buffer;
      if (docPtr + docLen > docBuf.byteLength) {
        throw new RangeError(
          `WASM alloc returned out-of-bounds document buffer [${docPtr}, ${docPtr + docLen}) for memory size ${docBuf.byteLength}`,
        );
      }
      new Uint8Array(docBuf, docPtr, docLen).set(docBytes);
    }

    cfgPtr = alloc(cfgLen | 0) >>> 0;
    if (cfgLen > 0) {
      // Refresh memory.buffer again before writing cfgBytes because the second
      // alloc may grow linear memory and detach views from the previous buffer.
      const cfgBuf = memory.buffer;
      if (cfgPtr + cfgLen > cfgBuf.byteLength) {
        throw new RangeError(
          `WASM alloc returned out-of-bounds config buffer [${cfgPtr}, ${cfgPtr + cfgLen}) for memory size ${cfgBuf.byteLength}`,
        );
      }
      new Uint8Array(cfgBuf, cfgPtr, cfgLen).set(cfgBytes);
    }

    outPtr =
      compile_utf8_with_config(
        docPtr | 0,
        docLen | 0,
        cfgPtr | 0,
        cfgLen | 0,
        flagsI32,
      ) >>> 0;

    // Re-read memory.buffer after compile_utf8_with_config because memory.grow detaches previous views.
    const envelope = readEnvelopePayload(
      memory,
      outPtr,
      "compile_utf8_with_config",
    );
    outAllocLen = envelope.outAllocLen;

    return decodeEnvelope(envelope.status, envelope.payloadBytes);
  } finally {
    if (outPtr !== null && outAllocLen > 0) {
      dealloc(outPtr | 0, outAllocLen | 0);
    }
    if (cfgPtr !== null) {
      dealloc(cfgPtr | 0, cfgLen | 0);
    }
    if (docPtr !== null) {
      dealloc(docPtr | 0, docLen | 0);
    }
  }
}

/**
 * Compile a UTF-8 Markdown ADR string using an instantiated ErgoViz WASM module.
 *
 * @param {WebAssembly.Instance | { instance: WebAssembly.Instance }} instance
 * @param {string} markdownText
 * @param {{ expandAll?: boolean, flags?: number, configYaml?: string }} [options={}]
 */
export function compileWithInstance(instance, markdownText, options = {}) {
  if (typeof markdownText !== "string") {
    throw new TypeError("markdownText must be a string");
  }
  if (options === null || typeof options !== "object") {
    throw new TypeError("options must be an object");
  }

  const { expandAll = false, flags, configYaml } = options;
  if (typeof expandAll !== "boolean") {
    throw new TypeError("options.expandAll must be a boolean");
  }
  if (configYaml !== undefined && typeof configYaml !== "string") {
    throw new TypeError("options.configYaml must be a string");
  }

  let flagBits;
  if (flags !== undefined) {
    const normalized = normalizeFlagsI32(flags);
    flagBits = expandAll ? (normalized | FLAG_EXPAND_ALL) | 0 : normalized;
  } else {
    flagBits = expandAll ? FLAG_EXPAND_ALL : 0;
  }

  const encoder = new TextEncoder();
  const inBytes = encoder.encode(markdownText);
  if (configYaml !== undefined) {
    const cfgBytes = encoder.encode(configYaml);
    return compileRawBytesWithConfig(instance, inBytes, cfgBytes, flagBits);
  }
  return compileRawBytesWithInstance(instance, inBytes, flagBits);
}

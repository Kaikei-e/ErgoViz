;; Zero-dependency WASI Preview 1 runner for ErgoViz Core WASM binaries.
;;
;; Invocation:
;;   wasmtime run --preload ergoviz=<path-to-ergoviz.wasm> \
;;     [--env ERGOVIZ_FLAGS=<int>] [--env ERGOVIZ_CONFIG_LEN=<bytes>] \
;;     hosts/wasmtime/runner.wat
;;
;; Contract (ADR-000005 / ADR-000007 / ADR-000008):
;;   - Imports linear memory and ABI functions from module "ergoviz".
;;   - Re-exports linear memory as "memory" for WASI Preview 1.
;;   - All scratch, environment, input, and split buffers are allocated and freed
;;     exclusively through ergoviz.alloc / ergoviz.dealloc so runner.wat never
;;     touches fixed addresses owned by the MoonBit runtime.
;;   - Reads optional ERGOVIZ_FLAGS=<signed/unsigned 32-bit decimal int> (default 0).
;;   - Reads optional ERGOVIZ_CONFIG_LEN=<non-negative 32-bit decimal int> (default 0).
;;   - Reads all bytes from stdin (fd 0) into a dynamically growing buffer.
;;   - When ERGOVIZ_CONFIG_LEN == 0, calls ergoviz.compile_utf8(in_ptr, in_len, flags).
;;   - When ERGOVIZ_CONFIG_LEN > 0, splits stdin into [0..config_len) as cfg and
;;     [config_len..in_len) as doc in separate ergoviz.alloc buffers and calls
;;     ergoviz.compile_utf8_with_config(doc_ptr, doc_len, cfg_ptr, config_len, flags).
;;   - Writes all payload_len bytes from out_ptr + 8 to stdout (fd 1) in a loop.
;;   - Frees all allocated buffers on both success and error paths, then calls proc_exit(status).
;;   - Exits with code 2 on malformed env vars, ERGOVIZ_CONFIG_LEN > in_len, or WASI I/O failures.

(module
  ;; Imported Core WASM ErgoViz ABI
  (import "ergoviz" "memory" (memory 0))
  (import "ergoviz" "alloc" (func $alloc (param i32) (result i32)))
  (import "ergoviz" "dealloc" (func $dealloc (param i32 i32)))
  (import "ergoviz" "compile_utf8"
    (func $compile_utf8 (param i32 i32 i32) (result i32)))
  (import "ergoviz" "compile_utf8_with_config"
    (func $compile_utf8_with_config (param i32 i32 i32 i32 i32) (result i32)))

  ;; Imported WASI Preview 1 host functions
  (import "wasi_snapshot_preview1" "fd_read"
    (func $fd_read (param i32 i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_write"
    (func $fd_write (param i32 i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "environ_sizes_get"
    (func $environ_sizes_get (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "environ_get"
    (func $environ_get (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "proc_exit"
    (func $proc_exit (param i32)))

  ;; WASI Preview 1 requires the command module to export "memory".
  (export "memory" (memory 0))

  ;; Check whether NUL-terminated string at $p starts with "ERGOVIZ_FLAGS=".
  ;; Inspects one byte at a time so comparison stops immediately on NUL.
  (func $match_ergoviz_flags (param $p i32) (result i32)
    (if (i32.ne (i32.load8_u (local.get $p)) (i32.const 69)) (then (return (i32.const 0)))) ;; E
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 82)) (then (return (i32.const 0)))) ;; R
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 2))) (i32.const 71)) (then (return (i32.const 0)))) ;; G
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 3))) (i32.const 79)) (then (return (i32.const 0)))) ;; O
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 4))) (i32.const 86)) (then (return (i32.const 0)))) ;; V
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 5))) (i32.const 73)) (then (return (i32.const 0)))) ;; I
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 6))) (i32.const 90)) (then (return (i32.const 0)))) ;; Z
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 7))) (i32.const 95)) (then (return (i32.const 0)))) ;; _
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 8))) (i32.const 70)) (then (return (i32.const 0)))) ;; F
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 9))) (i32.const 76)) (then (return (i32.const 0)))) ;; L
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 10))) (i32.const 65)) (then (return (i32.const 0)))) ;; A
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 11))) (i32.const 71)) (then (return (i32.const 0)))) ;; G
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 12))) (i32.const 83)) (then (return (i32.const 0)))) ;; S
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 13))) (i32.const 61)) (then (return (i32.const 0)))) ;; =
    (i32.const 1)
  )

  ;; Check whether NUL-terminated string at $p starts with "ERGOVIZ_CONFIG_LEN=".
  ;; Inspects one byte at a time so comparison stops immediately on NUL.
  (func $match_ergoviz_config_len (param $p i32) (result i32)
    (if (i32.ne (i32.load8_u (local.get $p)) (i32.const 69)) (then (return (i32.const 0)))) ;; E
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 82)) (then (return (i32.const 0)))) ;; R
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 2))) (i32.const 71)) (then (return (i32.const 0)))) ;; G
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 3))) (i32.const 79)) (then (return (i32.const 0)))) ;; O
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 4))) (i32.const 86)) (then (return (i32.const 0)))) ;; V
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 5))) (i32.const 73)) (then (return (i32.const 0)))) ;; I
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 6))) (i32.const 90)) (then (return (i32.const 0)))) ;; Z
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 7))) (i32.const 95)) (then (return (i32.const 0)))) ;; _
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 8))) (i32.const 67)) (then (return (i32.const 0)))) ;; C
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 9))) (i32.const 79)) (then (return (i32.const 0)))) ;; O
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 10))) (i32.const 78)) (then (return (i32.const 0)))) ;; N
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 11))) (i32.const 70)) (then (return (i32.const 0)))) ;; F
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 12))) (i32.const 73)) (then (return (i32.const 0)))) ;; I
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 13))) (i32.const 71)) (then (return (i32.const 0)))) ;; G
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 14))) (i32.const 95)) (then (return (i32.const 0)))) ;; _
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 15))) (i32.const 76)) (then (return (i32.const 0)))) ;; L
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 16))) (i32.const 69)) (then (return (i32.const 0)))) ;; E
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 17))) (i32.const 78)) (then (return (i32.const 0)))) ;; N
    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 18))) (i32.const 61)) (then (return (i32.const 0)))) ;; =
    (i32.const 1)
  )

  ;; Parse NUL-terminated signed/unsigned 32-bit decimal integer at $p.
  ;; Returns packed i64:
  ;;   high 32 bits == 0 -> ok, low 32 bits hold parsed i32 bit pattern
  ;;   high 32 bits != 0 -> malformed or out-of-range value
  (func $parse_flags_value (param $p i32) (result i64)
    (local $ch i32)
    (local $neg i32)
    (local $digits i32)
    (local $acc i64)
    (local $limit i64)

    (local.set $ch (i32.load8_u (local.get $p)))
    (if (i32.eqz (local.get $ch))
      (then (return (i64.const 0x100000000))))

    (if (i32.eq (local.get $ch) (i32.const 45)) ;; '-'
      (then
        (local.set $neg (i32.const 1))
        (local.set $p (i32.add (local.get $p) (i32.const 1))))
      (else
        (if (i32.eq (local.get $ch) (i32.const 43)) ;; '+'
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))))))

    (local.set $limit
      (select
        (i64.const 0x80000000)
        (i64.const 0xffffffff)
        (local.get $neg)))

    (block $done
      (loop $digit_loop
        (local.set $ch (i32.load8_u (local.get $p)))
        (br_if $done (i32.eqz (local.get $ch)))
        (if (i32.or
              (i32.lt_u (local.get $ch) (i32.const 48))
              (i32.gt_u (local.get $ch) (i32.const 57)))
          (then (return (i64.const 0x100000000))))
        (local.set $acc
          (i64.add
            (i64.mul (local.get $acc) (i64.const 10))
            (i64.extend_i32_u (i32.sub (local.get $ch) (i32.const 48)))))
        (if (i64.gt_u (local.get $acc) (local.get $limit))
          (then (return (i64.const 0x100000000))))
        (local.set $digits (i32.add (local.get $digits) (i32.const 1)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $digit_loop)))

    (if (i32.eqz (local.get $digits))
      (then (return (i64.const 0x100000000))))

    (if (local.get $neg)
      (then
        (local.set $acc (i64.sub (i64.const 0) (local.get $acc)))))

    (i64.extend_i32_u (i32.wrap_i64 (local.get $acc)))
  )

  ;; Parse NUL-terminated non-negative 32-bit decimal integer at $p
  ;; (ASCII digits '0'..'9' only, value in [0, 0x7fffffff]).
  ;; Returns packed i64:
  ;;   high 32 bits == 0 -> ok, low 32 bits hold parsed i32 value
  ;;   high 32 bits != 0 -> empty, malformed, or out-of-range value
  (func $parse_config_len_value (param $p i32) (result i64)
    (local $ch i32)
    (local $digits i32)
    (local $acc i64)

    (local.set $ch (i32.load8_u (local.get $p)))
    (if (i32.eqz (local.get $ch))
      (then (return (i64.const 0x100000000))))

    (block $done
      (loop $digit_loop
        (local.set $ch (i32.load8_u (local.get $p)))
        (br_if $done (i32.eqz (local.get $ch)))
        (if (i32.or
              (i32.lt_u (local.get $ch) (i32.const 48))
              (i32.gt_u (local.get $ch) (i32.const 57)))
          (then (return (i64.const 0x100000000))))
        (local.set $acc
          (i64.add
            (i64.mul (local.get $acc) (i64.const 10))
            (i64.extend_i32_u (i32.sub (local.get $ch) (i32.const 48)))))
        (if (i64.gt_u (local.get $acc) (i64.const 0x7fffffff))
          (then (return (i64.const 0x100000000))))
        (local.set $digits (i32.add (local.get $digits) (i32.const 1)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $digit_loop)))

    (if (i32.eqz (local.get $digits))
      (then (return (i64.const 0x100000000))))

    (i64.extend_i32_u (i32.wrap_i64 (local.get $acc)))
  )

  ;; Read optional ERGOVIZ_FLAGS and ERGOVIZ_CONFIG_LEN from WASI environment.
  ;; On success stores flags at scratch+0 and config_len at scratch+4 and returns 0.
  ;; On error returns 1 after releasing any temporary allocations.
  (func $read_env_vars (param $scratch i32) (result i32)
    (local $errno i32)
    (local $count i32)
    (local $buf_size i32)
    (local $ptrs_alloc_size i32)
    (local $ptrs_raw i32)
    (local $ptrs i32)
    (local $env_buf i32)
    (local $i i32)
    (local $entry_ptr i32)
    (local $parsed i64)
    (local $flags i32)
    (local $config_len i32)
    (local $err i32)

    (local.set $errno
      (call $environ_sizes_get
        (local.get $scratch)
        (i32.add (local.get $scratch) (i32.const 4))))
    (if (i32.ne (local.get $errno) (i32.const 0))
      (then (return (i32.const 1))))

    (local.set $count (i32.load (local.get $scratch)))
    (local.set $buf_size (i32.load (i32.add (local.get $scratch) (i32.const 4))))
    (if (i32.or (i32.eqz (local.get $count)) (i32.eqz (local.get $buf_size)))
      (then
        (i32.store (local.get $scratch) (i32.const 0))
        (i32.store (i32.add (local.get $scratch) (i32.const 4)) (i32.const 0))
        (return (i32.const 0))))

    ;; Guard against i32 overflow when computing count * 4 + 3 (<= 0x7ffffffb)
    ;; and against buf_size > 0x7fffffff (signed i32 clamp in alloc).
    (if (i32.gt_u (local.get $count) (i32.const 0x1ffffffe))
      (then (return (i32.const 1))))
    (if (i32.gt_u (local.get $buf_size) (i32.const 0x7fffffff))
      (then (return (i32.const 1))))

    (local.set $ptrs_alloc_size
      (i32.add (i32.shl (local.get $count) (i32.const 2)) (i32.const 3)))
    (local.set $ptrs_raw (call $alloc (local.get $ptrs_alloc_size)))
    (local.set $ptrs
      (i32.and (i32.add (local.get $ptrs_raw) (i32.const 3)) (i32.const -4)))
    (local.set $env_buf (call $alloc (local.get $buf_size)))

    (local.set $errno (call $environ_get (local.get $ptrs) (local.get $env_buf)))
    (if (i32.ne (local.get $errno) (i32.const 0))
      (then
        (call $dealloc (local.get $env_buf) (local.get $buf_size))
        (call $dealloc (local.get $ptrs_raw) (local.get $ptrs_alloc_size))
        (return (i32.const 1))))

    (local.set $flags (i32.const 0))
    (local.set $config_len (i32.const 0))
    (local.set $err (i32.const 0))
    (local.set $i (i32.const 0))
    (block $env_done
      (loop $env_loop
        (br_if $env_done (i32.ge_u (local.get $i) (local.get $count)))
        (local.set $entry_ptr
          (i32.load (i32.add (local.get $ptrs) (i32.shl (local.get $i) (i32.const 2)))))
        (if (call $match_ergoviz_flags (local.get $entry_ptr))
          (then
            (local.set $parsed
              (call $parse_flags_value
                (i32.add (local.get $entry_ptr) (i32.const 14))))
            (if (i64.ne (i64.shr_u (local.get $parsed) (i64.const 32)) (i64.const 0))
              (then
                (local.set $err (i32.const 1))
                (br $env_done)))
            (local.set $flags (i32.wrap_i64 (local.get $parsed))))
          (else
            (if (call $match_ergoviz_config_len (local.get $entry_ptr))
              (then
                (local.set $parsed
                  (call $parse_config_len_value
                    (i32.add (local.get $entry_ptr) (i32.const 19))))
                (if (i64.ne (i64.shr_u (local.get $parsed) (i64.const 32)) (i64.const 0))
                  (then
                    (local.set $err (i32.const 1))
                    (br $env_done)))
                (local.set $config_len (i32.wrap_i64 (local.get $parsed)))))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $env_loop)))

    (call $dealloc (local.get $env_buf) (local.get $buf_size))
    (call $dealloc (local.get $ptrs_raw) (local.get $ptrs_alloc_size))
    (if (local.get $err)
      (then (return (i32.const 1))))

    (i32.store (local.get $scratch) (local.get $flags))
    (i32.store (i32.add (local.get $scratch) (i32.const 4)) (local.get $config_len))
    (i32.const 0)
  )

  ;; WASI Preview 1 command entry point.
  (func $_start (export "_start")
    (local $scratch_raw i32)
    (local $scratch i32)
    (local $flags i32)
    (local $config_len i32)
    (local $cap i32)
    (local $in_len i32)
    (local $in_buf i32)
    (local $new_cap i32)
    (local $new_buf i32)
    (local $cfg_buf i32)
    (local $doc_buf i32)
    (local $doc_len i32)
    (local $errno i32)
    (local $nread i32)
    (local $out_ptr i32)
    (local $status i32)
    (local $payload_len i32)
    (local $out_alloc_len i32)
    (local $written i32)
    (local $nwritten i32)
    (local $exit_code i32)

    ;; Allocate 16 bytes so a 4-byte aligned 12-byte WASI scratch block fits inside.
    ;;   scratch + 0: iov.buf / env_count / parsed flags
    ;;   scratch + 4: iov.len / env_buf_size / parsed config_len
    ;;   scratch + 8: nread / nwritten
    (local.set $scratch_raw (call $alloc (i32.const 16)))
    (local.set $scratch
      (i32.and (i32.add (local.get $scratch_raw) (i32.const 3)) (i32.const -4)))

    ;; Parse optional ERGOVIZ_FLAGS and ERGOVIZ_CONFIG_LEN from WASI environment.
    (if (call $read_env_vars (local.get $scratch))
      (then
        (call $dealloc (local.get $scratch_raw) (i32.const 16))
        (call $proc_exit (i32.const 2))
        (return)))
    (local.set $flags (i32.load (local.get $scratch)))
    (local.set $config_len (i32.load (i32.add (local.get $scratch) (i32.const 4))))

    ;; Read all bytes from stdin (fd 0) into a dynamically growing buffer.
    (local.set $cap (i32.const 4096))
    (local.set $in_len (i32.const 0))
    (local.set $in_buf (call $alloc (local.get $cap)))

    (block $read_done
      (loop $read_loop
        (if (i32.ge_u (local.get $in_len) (local.get $cap))
          (then
            (if (i32.gt_u (local.get $cap) (i32.const 0x3fffffff))
              (then
                (call $dealloc (local.get $in_buf) (local.get $cap))
                (call $dealloc (local.get $scratch_raw) (i32.const 16))
                (call $proc_exit (i32.const 2))
                (return)))
            (local.set $new_cap (i32.shl (local.get $cap) (i32.const 1)))
            (local.set $new_buf (call $alloc (local.get $new_cap)))
            (memory.copy (local.get $new_buf) (local.get $in_buf) (local.get $in_len))
            (call $dealloc (local.get $in_buf) (local.get $cap))
            (local.set $in_buf (local.get $new_buf))
            (local.set $cap (local.get $new_cap))))

        (i32.store (local.get $scratch) (i32.add (local.get $in_buf) (local.get $in_len)))
        (i32.store
          (i32.add (local.get $scratch) (i32.const 4))
          (i32.sub (local.get $cap) (local.get $in_len)))
        (i32.store (i32.add (local.get $scratch) (i32.const 8)) (i32.const 0))

        (local.set $errno
          (call $fd_read
            (i32.const 0)
            (local.get $scratch)
            (i32.const 1)
            (i32.add (local.get $scratch) (i32.const 8))))
        (if (i32.ne (local.get $errno) (i32.const 0))
          (then
            (call $dealloc (local.get $in_buf) (local.get $cap))
            (call $dealloc (local.get $scratch_raw) (i32.const 16))
            (call $proc_exit (i32.const 2))
            (return)))

        (local.set $nread (i32.load (i32.add (local.get $scratch) (i32.const 8))))
        (br_if $read_done (i32.eqz (local.get $nread)))
        (if (i32.gt_u (local.get $nread) (i32.sub (local.get $cap) (local.get $in_len)))
          (then
            (call $dealloc (local.get $in_buf) (local.get $cap))
            (call $dealloc (local.get $scratch_raw) (i32.const 16))
            (call $proc_exit (i32.const 2))
            (return)))
        (local.set $in_len (i32.add (local.get $in_len) (local.get $nread)))
        (br $read_loop)))

    ;; Reject ERGOVIZ_CONFIG_LEN exceeding total stdin length without leaking buffers.
    (if (i32.gt_u (local.get $config_len) (local.get $in_len))
      (then
        (call $dealloc (local.get $in_buf) (local.get $cap))
        (call $dealloc (local.get $scratch_raw) (i32.const 16))
        (call $proc_exit (i32.const 2))
        (return)))

    ;; Invoke ErgoViz compiler ABI (compile_utf8 or compile_utf8_with_config)
    ;; and decode the 8-byte LE envelope header.
    (if (i32.eqz (local.get $config_len))
      (then
        (local.set $out_ptr
          (call $compile_utf8 (local.get $in_buf) (local.get $in_len) (local.get $flags))))
      (else
        (local.set $doc_len (i32.sub (local.get $in_len) (local.get $config_len)))
        (local.set $cfg_buf (call $alloc (local.get $config_len)))
        (local.set $doc_buf (call $alloc (local.get $doc_len)))
        (memory.copy (local.get $cfg_buf) (local.get $in_buf) (local.get $config_len))
        (if (i32.gt_u (local.get $doc_len) (i32.const 0))
          (then
            (memory.copy
              (local.get $doc_buf)
              (i32.add (local.get $in_buf) (local.get $config_len))
              (local.get $doc_len))))
        (local.set $out_ptr
          (call $compile_utf8_with_config
            (local.get $doc_buf)
            (local.get $doc_len)
            (local.get $cfg_buf)
            (local.get $config_len)
            (local.get $flags)))))
    (local.set $status (i32.load align=1 (local.get $out_ptr)))
    (local.set $payload_len
      (i32.load align=1 (i32.add (local.get $out_ptr) (i32.const 4))))
    (local.set $out_alloc_len (i32.add (local.get $payload_len) (i32.const 8)))
    (local.set $exit_code (local.get $status))

    ;; Write all payload bytes starting at out_ptr + 8 to stdout (fd 1).
    (local.set $written (i32.const 0))
    (block $write_done
      (loop $write_loop
        (br_if $write_done (i32.ge_u (local.get $written) (local.get $payload_len)))
        (i32.store
          (local.get $scratch)
          (i32.add (i32.add (local.get $out_ptr) (i32.const 8)) (local.get $written)))
        (i32.store
          (i32.add (local.get $scratch) (i32.const 4))
          (i32.sub (local.get $payload_len) (local.get $written)))
        (i32.store (i32.add (local.get $scratch) (i32.const 8)) (i32.const 0))

        (local.set $errno
          (call $fd_write
            (i32.const 1)
            (local.get $scratch)
            (i32.const 1)
            (i32.add (local.get $scratch) (i32.const 8))))
        (if (i32.ne (local.get $errno) (i32.const 0))
          (then
            (local.set $exit_code (i32.const 2))
            (br $write_done)))

        (local.set $nwritten (i32.load (i32.add (local.get $scratch) (i32.const 8))))
        (if (i32.or
              (i32.eqz (local.get $nwritten))
              (i32.gt_u
                (local.get $nwritten)
                (i32.sub (local.get $payload_len) (local.get $written))))
          (then
            (local.set $exit_code (i32.const 2))
            (br $write_done)))

        (local.set $written (i32.add (local.get $written) (local.get $nwritten)))
        (br $write_loop)))

    ;; Release all allocated buffers on both success and write-error paths,
    ;; then exit with envelope status (or 2 on WASI I/O failure).
    (call $dealloc (local.get $out_ptr) (local.get $out_alloc_len))
    (if (i32.gt_u (local.get $config_len) (i32.const 0))
      (then
        (call $dealloc (local.get $doc_buf) (local.get $doc_len))
        (call $dealloc (local.get $cfg_buf) (local.get $config_len))))
    (call $dealloc (local.get $in_buf) (local.get $cap))
    (call $dealloc (local.get $scratch_raw) (i32.const 16))
    (call $proc_exit (local.get $exit_code))
  )
)

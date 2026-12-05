;; Zero-dependency WASI Preview 1 runner for ErgoViz Core WASM binaries.
;;
;; Invocation:
;;   wasmtime run --preload ergoviz=<path-to-ergoviz.wasm> \
;;     [--env ERGOVIZ_FLAGS=<int>] hosts/wasmtime/runner.wat
;;
;; Contract (ADR-000005 / ADR-000007):
;;   - Imports linear memory and ABI functions from module "ergoviz".
;;   - Re-exports linear memory as "memory" for WASI Preview 1.
;;   - All scratch, environment, and input buffers are allocated and freed
;;     exclusively through ergoviz.alloc / ergoviz.dealloc so runner.wat never
;;     touches fixed addresses owned by the MoonBit runtime.
;;   - Reads optional ERGOVIZ_FLAGS=<signed/unsigned 32-bit decimal int> (default 0).
;;   - Reads all bytes from stdin (fd 0) into a dynamically growing buffer.
;;   - Calls ergoviz.compile_utf8(in_ptr, in_len, flags).
;;   - Writes all payload_len bytes from out_ptr + 8 to stdout (fd 1) in a loop.
;;   - Frees output, input, and scratch buffers, then calls proc_exit(status).
;;   - Exits with code 2 on malformed ERGOVIZ_FLAGS or WASI I/O failures.

(module
  ;; Imported Core WASM ErgoViz ABI
  (import "ergoviz" "memory" (memory 0))
  (import "ergoviz" "alloc" (func $alloc (param i32) (result i32)))
  (import "ergoviz" "dealloc" (func $dealloc (param i32 i32)))
  (import "ergoviz" "compile_utf8"
    (func $compile_utf8 (param i32 i32 i32) (result i32)))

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

  ;; Read optional ERGOVIZ_FLAGS from WASI environment using aligned scratch memory.
  ;; Returns packed i64: high 32 bits == 0 on success, non-zero on error.
  (func $read_env_flags (param $scratch i32) (result i64)
    (local $errno i32)
    (local $count i32)
    (local $buf_size i32)
    (local $ptrs_alloc_size i32)
    (local $ptrs_raw i32)
    (local $ptrs i32)
    (local $env_buf i32)
    (local $i i32)
    (local $entry_ptr i32)
    (local $result i64)

    (local.set $errno
      (call $environ_sizes_get
        (local.get $scratch)
        (i32.add (local.get $scratch) (i32.const 4))))
    (if (i32.ne (local.get $errno) (i32.const 0))
      (then (return (i64.const 0x100000000))))

    (local.set $count (i32.load (local.get $scratch)))
    (local.set $buf_size (i32.load (i32.add (local.get $scratch) (i32.const 4))))
    (if (i32.or (i32.eqz (local.get $count)) (i32.eqz (local.get $buf_size)))
      (then (return (i64.const 0))))

    ;; Guard against i32 overflow when computing count * 4 + 3 (<= 0x7ffffffb)
    ;; and against buf_size > 0x7fffffff (signed i32 clamp in alloc).
    (if (i32.gt_u (local.get $count) (i32.const 0x1ffffffe))
      (then (return (i64.const 0x100000000))))
    (if (i32.gt_u (local.get $buf_size) (i32.const 0x7fffffff))
      (then (return (i64.const 0x100000000))))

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
        (return (i64.const 0x100000000))))

    (local.set $result (i64.const 0))
    (local.set $i (i32.const 0))
    (block $env_done
      (loop $env_loop
        (br_if $env_done (i32.ge_u (local.get $i) (local.get $count)))
        (local.set $entry_ptr
          (i32.load (i32.add (local.get $ptrs) (i32.shl (local.get $i) (i32.const 2)))))
        (if (call $match_ergoviz_flags (local.get $entry_ptr))
          (then
            (local.set $result
              (call $parse_flags_value
                (i32.add (local.get $entry_ptr) (i32.const 14))))
            (br_if $env_done
              (i64.ne (i64.shr_u (local.get $result) (i64.const 32)) (i64.const 0)))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $env_loop)))

    (call $dealloc (local.get $env_buf) (local.get $buf_size))
    (call $dealloc (local.get $ptrs_raw) (local.get $ptrs_alloc_size))
    (local.get $result)
  )

  ;; WASI Preview 1 command entry point.
  (func $_start (export "_start")
    (local $scratch_raw i32)
    (local $scratch i32)
    (local $flags_res i64)
    (local $flags i32)
    (local $cap i32)
    (local $in_len i32)
    (local $in_buf i32)
    (local $new_cap i32)
    (local $new_buf i32)
    (local $errno i32)
    (local $nread i32)
    (local $out_ptr i32)
    (local $status i32)
    (local $payload_len i32)
    (local $out_alloc_len i32)
    (local $written i32)
    (local $nwritten i32)

    ;; Allocate 16 bytes so a 4-byte aligned 12-byte WASI scratch block fits inside.
    ;;   scratch + 0: iov.buf / env_count
    ;;   scratch + 4: iov.len / env_buf_size
    ;;   scratch + 8: nread / nwritten
    (local.set $scratch_raw (call $alloc (i32.const 16)))
    (local.set $scratch
      (i32.and (i32.add (local.get $scratch_raw) (i32.const 3)) (i32.const -4)))

    ;; Parse optional ERGOVIZ_FLAGS from WASI environment.
    (local.set $flags_res (call $read_env_flags (local.get $scratch)))
    (if (i64.ne (i64.shr_u (local.get $flags_res) (i64.const 32)) (i64.const 0))
      (then
        (call $dealloc (local.get $scratch_raw) (i32.const 16))
        (call $proc_exit (i32.const 2))
        (return)))
    (local.set $flags (i32.wrap_i64 (local.get $flags_res)))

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

    ;; Invoke ErgoViz compiler ABI and decode 8-byte LE envelope header.
    (local.set $out_ptr
      (call $compile_utf8 (local.get $in_buf) (local.get $in_len) (local.get $flags)))
    (local.set $status (i32.load align=1 (local.get $out_ptr)))
    (local.set $payload_len
      (i32.load align=1 (i32.add (local.get $out_ptr) (i32.const 4))))
    (local.set $out_alloc_len (i32.add (local.get $payload_len) (i32.const 8)))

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
            (call $dealloc (local.get $out_ptr) (local.get $out_alloc_len))
            (call $dealloc (local.get $in_buf) (local.get $cap))
            (call $dealloc (local.get $scratch_raw) (i32.const 16))
            (call $proc_exit (i32.const 2))
            (return)))

        (local.set $nwritten (i32.load (i32.add (local.get $scratch) (i32.const 8))))
        (if (i32.or
              (i32.eqz (local.get $nwritten))
              (i32.gt_u
                (local.get $nwritten)
                (i32.sub (local.get $payload_len) (local.get $written))))
          (then
            (call $dealloc (local.get $out_ptr) (local.get $out_alloc_len))
            (call $dealloc (local.get $in_buf) (local.get $cap))
            (call $dealloc (local.get $scratch_raw) (i32.const 16))
            (call $proc_exit (i32.const 2))
            (return)))

        (local.set $written (i32.add (local.get $written) (local.get $nwritten)))
        (br $write_loop)))

    ;; Release output, input, and scratch buffers, then exit with envelope status.
    (call $dealloc (local.get $out_ptr) (local.get $out_alloc_len))
    (call $dealloc (local.get $in_buf) (local.get $cap))
    (call $dealloc (local.get $scratch_raw) (i32.const 16))
    (call $proc_exit (local.get $status))
  )
)

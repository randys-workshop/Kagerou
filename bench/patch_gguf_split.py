#!/usr/bin/env python3
"""Rewrite a single-file Qwen4 GGUF into shard 0 of a 2-shard split (pairing with a PLE shard).

Never modifies the input file in place when src != dst. Preserves all metadata,
tensor descriptors, and alignment, and adds split.no=0, split.count=2,
split.tensors.count=(n_tensors + extra_tensors).
"""

from __future__ import annotations

import shutil
import struct
import sys
from pathlib import Path

VAL_FMT = {0: "<B", 1: "<b", 2: "<H", 3: "<h", 4: "<I", 5: "<i", 6: "<f", 7: "<?", 10: "<Q", 11: "<q", 12: "<d"}


def read_str_bytes(f) -> tuple[bytes, str]:
    n_raw = f.read(8)
    n = struct.unpack("<Q", n_raw)[0]
    s_raw = f.read(n)
    return n_raw + s_raw, s_raw.decode("utf-8", errors="replace")


def read_val_bytes(f, t: int) -> tuple[bytes, object]:
    if t == 8:
        raw, s = read_str_bytes(f)
        return raw, s
    if t == 9:
        et_raw = f.read(4)
        cnt_raw = f.read(8)
        et = struct.unpack("<I", et_raw)[0]
        cnt = struct.unpack("<Q", cnt_raw)[0]
        parts = [et_raw, cnt_raw]
        for _ in range(cnt):
            b, _ = read_val_bytes(f, et)
            parts.append(b)
        return b"".join(parts), None
    fmt = VAL_FMT[t]
    raw = f.read(struct.calcsize(fmt))
    return raw, struct.unpack(fmt, raw)[0]


def pack_kv_u16(key: str, val: int) -> bytes:
    kb = key.encode("utf-8")
    return struct.pack("<Q", len(kb)) + kb + struct.pack("<IH", 2, val)


def pack_kv_i32(key: str, val: int) -> bytes:
    kb = key.encode("utf-8")
    return struct.pack("<Q", len(kb)) + kb + struct.pack("<Ii", 5, val)


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(f"Usage: {sys.argv[0]} <src.gguf> <dst.gguf>")
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])

    with src.open("rb") as f:
        magic, ver, n_tensors, n_kv = struct.unpack("<4sIQQ", f.read(24))
        if magic != b"GGUF" or ver != 3:
            raise ValueError(f"Unsupported GGUF magic={magic} ver={ver}")

        alignment = 32
        kv_entries: list[bytes] = []
        for _ in range(n_kv):
            k_raw, key = read_str_bytes(f)
            t_raw = f.read(4)
            t = struct.unpack("<I", t_raw)[0]
            v_raw, val = read_val_bytes(f, t)
            if key == "general.alignment" and isinstance(val, int) and val > 0:
                alignment = val
            if key.startswith("split."):
                continue
            kv_entries.append(k_raw + t_raw + v_raw)

        # Append exact split keys expected by Splash-M1
        kv_entries.append(pack_kv_u16("split.no", 0))
        kv_entries.append(pack_kv_u16("split.count", 2))
        kv_entries.append(pack_kv_i32("split.tensors.count", n_tensors + 1))

        # Copy tensor info descriptors verbatim
        tensor_info_start = f.tell()
        for _ in range(n_tensors):
            read_str_bytes(f)  # name
            n_dims = struct.unpack("<I", f.read(4))[0]
            f.read(8 * n_dims)  # dims
            f.read(4 + 8)       # type + offset
        tensor_info_end = f.tell()
        f.seek(tensor_info_start)
        tensor_info_bytes = f.read(tensor_info_end - tensor_info_start)

        # Align source data start
        src_data_start = ((tensor_info_end + alignment - 1) // alignment) * alignment
        f.seek(src_data_start)

        dst.parent.mkdir(parents=True, exist_ok=True)
        with dst.open("wb") as out:
            out.write(struct.pack("<4sIQQ", magic, ver, n_tensors, len(kv_entries)))
            for entry in kv_entries:
                out.write(entry)
            out.write(tensor_info_bytes)
            pos = out.tell()
            pad = ((pos + alignment - 1) // alignment) * alignment - pos
            if pad:
                out.write(b"\x00" * pad)
            shutil.copyfileobj(f, out, length=16 * 1024 * 1024)

    print(
        f"Patched {src.name} -> {dst.name} | tensors={n_tensors} split.tensors.count={n_tensors + 1} "
        f"| kv={len(kv_entries)} | alignment={alignment} | dst_size={dst.stat().st_size / 1e9:.2f} GB"
    )


if __name__ == "__main__":
    main()

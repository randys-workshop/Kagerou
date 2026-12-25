#!/usr/bin/env python3
"""Read-only per-tensor SHA-256 overlap audit across GGUF models.

Compares two GGUF model sets (single file or directory of split shards) tensor-by-tensor
on name, dtype, shape, byte length, and SHA-256 digest without modifying either model.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
from pathlib import Path

VAL_FMT = {0: "<B", 1: "<b", 2: "<H", 3: "<h", 4: "<I", 5: "<i", 6: "<f", 7: "<?", 10: "<Q", 11: "<q", 12: "<d"}

# GGML type -> (block_elems, block_bytes) for exact tensor byte size calculation
GGML_TYPES: dict[int, tuple[int, int]] = {
    0: (1, 4),      # F32
    1: (1, 2),      # F16
    2: (32, 18),    # Q4_0
    3: (32, 20),    # Q4_1
    6: (32, 22),    # Q5_0
    7: (32, 24),    # Q5_1
    8: (32, 34),    # Q8_0
    9: (32, 36),    # Q8_1
    10: (256, 84),  # Q2_K
    11: (256, 110), # Q3_K
    12: (256, 144), # Q4_K
    13: (256, 176), # Q5_K
    14: (256, 210), # Q6_K
    15: (256, 292), # Q8_K
    16: (256, 66),  # IQ2_XXS
    17: (256, 74),  # IQ2_XS
    18: (256, 98),  # IQ3_XXS
    19: (256, 50),  # IQ1_S
    20: (32, 18),   # IQ4_NL
    21: (256, 110), # IQ3_S
    22: (256, 82),  # IQ2_S
    23: (256, 136), # IQ4_XS
    24: (1, 1),     # I8
    25: (1, 2),     # I16
    26: (1, 4),     # I32
    27: (1, 8),     # I64
    28: (1, 8),     # F64
    29: (256, 56),  # IQ1_M
    30: (1, 2),     # BF16
}


def read_str(f) -> str:
    n = struct.unpack("<Q", f.read(8))[0]
    return f.read(n).decode("utf-8", errors="replace")


def skip_val(f, t: int) -> object:
    if t == 8:
        return read_str(f)
    if t == 9:
        et = struct.unpack("<I", f.read(4))[0]
        cnt = struct.unpack("<Q", f.read(8))[0]
        for _ in range(cnt):
            skip_val(f, et)
        return None
    fmt = VAL_FMT[t]
    raw = f.read(struct.calcsize(fmt))
    return struct.unpack(fmt, raw)[0]


def tensor_nbytes(dims: list[int], gtype: int) -> int:
    if gtype not in GGML_TYPES:
        return -1
    elems = 1
    for d in dims:
        elems *= d
    blk_e, blk_b = GGML_TYPES[gtype]
    return (elems // blk_e) * blk_b


def index_model(path: Path) -> dict[str, dict]:
    files = sorted(path.glob("*.gguf")) if path.is_dir() else [path]
    if not files:
        raise FileNotFoundError(f"No .gguf files under {path}")
    out: dict[str, dict] = {}
    for fp in files:
        with fp.open("rb") as f:
            magic, ver, n_tensors, n_kv = struct.unpack("<4sIQQ", f.read(24))
            if magic != b"GGUF" or ver != 3:
                raise ValueError(f"Unsupported GGUF {fp}: magic={magic} ver={ver}")
            alignment = 32
            for _ in range(n_kv):
                k = read_str(f)
                t = struct.unpack("<I", f.read(4))[0]
                v = skip_val(f, t)
                if k == "general.alignment" and isinstance(v, int) and v > 0:
                    alignment = v
            infos = []
            for _ in range(n_tensors):
                name = read_str(f)
                nd = struct.unpack("<I", f.read(4))[0]
                dims = list(struct.unpack(f"<{nd}Q", f.read(8 * nd)))
                gtype, off = struct.unpack("<IQ", f.read(12))
                infos.append((name, dims, gtype, off))
            ti_end = f.tell()
            data_start = ((ti_end + alignment - 1) // alignment) * alignment

            # Derive exact byte lengths via next offset when unknown type
            sorted_offs = sorted(set(off for _, _, _, off in infos))
            file_data_len = fp.stat().st_size - data_start
            off_to_next: dict[int, int] = {}
            for i, off in enumerate(sorted_offs):
                off_to_next[off] = (sorted_offs[i + 1] - off) if i + 1 < len(sorted_offs) else (file_data_len - off)

            for name, dims, gtype, off in infos:
                nb = tensor_nbytes(dims, gtype)
                if nb <= 0:
                    nb = off_to_next[off]
                out[name] = {
                    "file": fp,
                    "offset": data_start + off,
                    "nbytes": nb,
                    "gtype": gtype,
                    "dims": dims,
                }
    return out


def sha256_slice(fp: Path, offset: int, nbytes: int, chunk: int = 8 * 1024 * 1024) -> str:
    h = hashlib.sha256()
    with fp.open("rb") as f:
        f.seek(offset)
        rem = nbytes
        while rem > 0:
            data = f.read(min(chunk, rem))
            if not data:
                break
            h.update(data)
            rem -= len(data)
    return h.hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("model_a", type=Path)
    ap.add_argument("model_b", type=Path)
    ap.add_argument("--json-out", type=Path, default=None)
    args = ap.parse_args()

    idx_a = index_model(args.model_a)
    idx_b = index_model(args.model_b)

    names_a, names_b = set(idx_a), set(idx_b)
    common = sorted(names_a & names_b)
    total_bytes_a = sum(v["nbytes"] for v in idx_a.values())
    total_bytes_b = sum(v["nbytes"] for v in idx_b.values())

    same_meta = 0
    same_bytes = 0
    same_bytes_count = 0
    same_meta_bytes = 0
    diff_examples: list[dict] = []
    identical_names: list[str] = []
    diff_type_count = 0

    def canonical_dims(d: list[int]) -> list[int]:
        out = list(d)
        while len(out) > 1 and out[-1] == 1:
            out.pop()
        return out

    for name in common:
        a, b = idx_a[name], idx_b[name]
        if a["gtype"] != b["gtype"] or canonical_dims(a["dims"]) != canonical_dims(b["dims"]) or a["nbytes"] != b["nbytes"]:
            diff_type_count += 1
            if len(diff_examples) < 10:
                diff_examples.append({"name": name, "reason": "layout_mismatch", "a_type": a["gtype"], "b_type": b["gtype"], "a_bytes": a["nbytes"], "b_bytes": b["nbytes"]})
            continue
        same_meta += 1
        same_meta_bytes += a["nbytes"]
        ha = sha256_slice(a["file"], a["offset"], a["nbytes"])
        hb = sha256_slice(b["file"], b["offset"], b["nbytes"])
        if ha == hb:
            same_bytes += a["nbytes"]
            same_bytes_count += 1
            identical_names.append(name)
        elif len(diff_examples) < 10:
            diff_examples.append({"name": name, "reason": "digest_diff", "bytes": a["nbytes"], "a_type": a["gtype"]})

    report = {
        "model_a": str(args.model_a),
        "model_b": str(args.model_b),
        "tensors_a": len(idx_a),
        "tensors_b": len(idx_b),
        "common_names": len(common),
        "only_a": len(names_a - names_b),
        "only_b": len(names_b - names_a),
        "layout_mismatch": diff_type_count,
        "layout_matched": same_meta,
        "layout_matched_bytes": same_meta_bytes,
        "identical_tensors": same_bytes_count,
        "identical_bytes": same_bytes,
        "total_bytes_a": total_bytes_a,
        "total_bytes_b": total_bytes_b,
        "overlap_pct_of_a": round(100.0 * same_bytes / max(1, total_bytes_a), 2),
        "overlap_pct_of_b": round(100.0 * same_bytes / max(1, total_bytes_b), 2),
        "identical_sample": identical_names[:20],
        "diff_sample": diff_examples,
    }

    print(f"=== Tensor SHA-256 Overlap Audit ===")
    print(f"A: {args.model_a} ({len(idx_a)} tensors, {total_bytes_a/1e9:.2f} GB)")
    print(f"B: {args.model_b} ({len(idx_b)} tensors, {total_bytes_b/1e9:.2f} GB)")
    print(f"Common names: {len(common)} | only_a={len(names_a - names_b)} | only_b={len(names_b - names_a)}")
    print(f"Layout matched: {same_meta} ({same_meta_bytes/1e9:.2f} GB) | Layout mismatch: {diff_type_count}")
    print(f"IDENTICAL (SHA-256): {same_bytes_count} tensors | {same_bytes/1e9:.2f} GB ({report['overlap_pct_of_a']}% of A, {report['overlap_pct_of_b']}% of B)")
    if identical_names:
        print(f"Sample identical: {', '.join(identical_names[:8])}")
    if diff_examples:
        print(f"Sample diffs: {diff_examples[:5]}")

    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(json.dumps(report, indent=2) + "\n")
        print(f"Saved JSON report to {args.json_out}")


if __name__ == "__main__":
    main()

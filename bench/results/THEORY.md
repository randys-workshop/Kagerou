# Theoretical Ceilings — Fable-5 (`Qwen4-35B-A3B` Q4_K_M) on Apple M1 Max (24-core)

## Hardware Specs
- **Chip:** Apple M1 Max (24-core GPU, 64 GB unified LPDDR5)
- **Nominal Memory Bandwidth:** ~400 GB/s (practical sustained GPU read bandwidth on M1 Max 24-core is typically **~310–350 GB/s**; to be measured directly with Metal copy).
- **On-disk Model Files:**
  - Shard 1 (weights): `22,183,445,792` bytes (~20.66 GiB / 22.18 GB)
  - Shard 2 (PLE n-gram table): `11,520,258,240` bytes (~10.73 GiB / 11.52 GB)
  - Draft (`DFlash2DraftModel`): `790,326,352` bytes (~753.7 MiB)
  - Live fixed memory reported by `/metrics`: `24,234,787,840` bytes (~22.57 GiB / 24.23 GB)

## Model Dimensions (`config.json` & `draft/config.json`)
- Layers: 40 (`hidden_size=2048`, `num_attention_heads=16`, `num_key_value_heads=2`, `head_dim=256`, `num_experts=256`)
- Vocabulary: `248,320`
- Draft: 5 sliding-window layers (`sliding_window=2048`, `block_size=8`, `draft_vocab_size=248,320`)

## Bandwidth Reality Check (Why Fable-5 Is Already Fast)
- Without speculation, a 3B-active Q4_K_M model (~2.0–2.4 GB/tok including dense + routed experts + LM head) at 320–350 GB/s sustained bandwidth would ceiling around **130–175 tok/s** (and typically 55–75% of that in practice).
- With **DFlash2 (`block_size=8`)** verifying multiple draft tokens per cycle, Fable-5 is already hitting:
  - **191.6 tok/s** on predictable sequential output (peak **192.7 tok/s**)
  - **170.8 tok/s** on structured JSON
  - **145.6 tok/s** on Python coding
  - **113.8 tok/s** mixed
- The biggest remaining gaps for **decode & prefill** are therefore:
  1. **PLE table residency (`11.5 GB`)**: Avoiding SSD reads during cold prefill & rare n-gram lookups.
  2. **KV bandwidth & footprint (`--kv-format=nvfp4`)**: Native 4-bit KV cuts KV memory and read traffic in half vs `int8`.
  3. **Prefill chunking (`--prefill-mode=full`)**: Eliminating bounded command-buffer splits on M1 (Apple7).
  4. **Verify-row policy (`--verify-rows=all` vs `auto`)**: Checking whether the built-in cost-line heuristic under-verifies on M1 Max.

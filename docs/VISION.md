# Kagerou (影狼) — Project Vision

**Organization:** Randy’s Workshop (`randys-workshop/Kagerou`)  
**Date:** December 25, 2026  
**Tagline:** *One engine. Multiple specialists. One harness. Any provider. Local-first.*

## Overview

Kagerou is evolving from a local LLM inference and benchmarking project into a high-performance AI inference engine, agent harness, and specialized model orchestration platform. Rather than building another generic local chat app, Kagerou provides the backend infrastructure to run a lean team of specialized models—each selected and measured for specific work—under full user control.

The objective is not simply maximizing tokens per second. It is **minimizing total time from task assignment to verified completion** while preserving reliability, privacy, security, and minimal resource consumption.

## Core Principles

- **Local-first, not local-only:** Every core feature runs locally with zero cloud account or API key; external providers are strictly optional and explicit.
- **Provider-agnostic:** Unified adapter boundary across local and remote backends.
- **Backend before chrome:** Performance, reliability, lifecycle control, and reproducible benchmarking take priority over frontend complexity.
- **Data-driven decisions:** Model assignments, optimizations, and architecture choices are backed by measured hardware runs recorded in `bench/results/`.
- **Minimal resource footprint:** Native Apple Silicon optimization, explicit memory budgets, no unnecessary agent swarms.
- **Modular boundaries:** Clean separation between inference, agent runtime, orchestration, evaluation, UI, and domain subsystems.
- **Security & privacy by design:** Explicit permissions, macOS Keychain credentials, read-only defaults for sensitive workflows, audit trails, and zero silent external data transfers.
- **Open-source transparency:** Reproducible benchmarks, documented architecture, and honest reporting of limits.

## The Five Core Components (+ Proposed DFIR Subsystem)

1. **Kagerou Engine** (Swift + Metal 3) — Native Apple Silicon inference engine focused on quantized MoE/hybrid execution, speculative decoding (`DFlash2` / `MTP`), KV/prompt caching, and rapid model switching. `Splash-M1 1.9.1-m1` serves as the current reference baseline and optional backend.
2. **Kagerou Harness** (Rust) — Headless agent runtime: execution loop, tool calling, permissions, sessions, checkpoints, error recovery, provider adapters, MCP/skills integration, and scoped SQLite/local-vector memory. Usable independently via CLI and local API without the GUI.
3. **Kagerou Workflows** (Rust) — Specialist bot definitions (`Engineer`, `Analyst`, `Researcher`, `Operator`, `Reviewer`), manual workflow selection, and future transparent automatic routing with sequential handoffs.
4. **Kagerou Bench** (Python) — Frozen throughput suite (`bench/bench.py`), capability evaluations, lifecycle/switching benchmarks, tensor-overlap auditing, and reproducible reporting in `bench/results/`.
5. **Kagerou Studio** (SwiftUI) — Minimal native macOS menu bar and management interface connected to the headless harness over Unix domain socket / local HTTP.
6. **Rolo (Proposed DFIR Subsystem, formerly Strata)** — Modular Digital Forensics and Incident Response platform integrated through the harness API/MCP layer with **zero** forensic dependencies inside `Kagerou Engine`. Preserves read-only evidence access, cryptographic hashing, parser version tracking, case isolation, and strict separation between verified forensic findings and AI-generated interpretations.

## Current Hardware & Baseline

- **Primary target:** Apple MacBook Pro · Apple M1 Max (24-core GPU) · 64 GB unified memory · macOS 27.3
- **Reference backend:** `Splash-M1 1.9.1-m1` (`E8` recipe, AC power)
  - `Fable-5 Q4_K_M`: `116.32 tok/s` mixed · `205.31` seq · `148.93` code · `177.22` JSON · `61.27` prose · `36.08 GB` peak RAM
  - `Agent-Venus-35BA3B Q4_K_M`: `107.55 tok/s` mixed · `203.69` seq · `120.27` code · `113.76` JSON · `86.39` 15K needle decode · `38.16 GB` peak RAM
  - `Fable-5 Q3_K_M`: `82.93 tok/s` mixed · `31.20 GB` peak RAM

## Roadmap Summary

1. **Phase 0:** Identity (`Randy’s Workshop`), Vision & Architecture docs *(this milestone)*.
2. **Phase 1:** Model Qualification (`capability_eval.py`, `tensor_hash_audit.py`, specialist candidate evals).
3. **Phase 2:** Native Engine parity (`DFlash2` block-8 drafting, `B=8` verify, shader archive caching, `BENCHMARK_VS_SPLASH.md`).
4. **Phase 3:** Rapid Model Lifecycle Management & optional content-addressed tensor dedup (only if Phase 1 hashes justify it).
5. **Phase 4:** Headless Rust Agent Harness (`kagerou-core`, `kagerou-providers`, `kagerou-tools`, `kagerou-harnessd`, `kagerou-cli`).
6. **Phase 5:** Persistent Scoped Memory & Skills (SQLite WAL + FTS5 + local vector retrieval).
7. **Phase 6:** Specialist Bots & Manual Workflows.
8. **Phase 7:** Kagerou Studio (lightweight SwiftUI connected over UDS/HTTP).
9. **Phase 8:** Transparent Auto Routing & Sequential Specialist Handoffs.
10. **Phase 9:** Public Open-Source Release & Proposed Rolo DFIR Integration.

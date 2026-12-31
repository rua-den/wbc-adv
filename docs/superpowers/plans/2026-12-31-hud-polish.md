# HUD polish Implementation Plan
> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax.
**Goal:** Soft, legible mobile HUD without touching runtime gameplay behavior.
**Architecture:** Main scene presentation only, shared native StyleBoxFlat skin and rounded HP ProgressBar. No new art or third-party dependencies.
**Tech Stack:** Godot 4.8 Compatibility, GDScript.
**Spec:** docs/superpowers/specs/2026-12-31-hud-polish-design.md
## Constraints
360×640; arena 360×440 at y70; existing navigation callbacks/text, icon semantics and 44px touch targets preserved; save and combat unchanged. 
## Review focus
Tiny health values, disabled buttons, perk overlay, narrow screen text, long wallet count.
- [x] Add actual entrypoint skin assertions; run RED.
- [x] Implement reusable rounded surfaces, buttons, pill counters, health bar with exact snapshot fraction and warning tint, softer modal surface.
- [x] Native import and all relevant existing entrypoint, combat, profile and renderer checks.
- [x] Attempt capture actual exported Web or native visuals if supported; document limitations and evidence.
- [x] Commit only targeted files and push non-force after verifying latest HEAD.

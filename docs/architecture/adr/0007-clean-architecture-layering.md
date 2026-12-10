# 0007: Clean Architecture layering (Widget → Controller → Service → Repository)
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: app

**In short:** The app's code is split into four layers (screens, screen logic, business rules, data access), and each layer only talks to the one directly below it.

**Links:** `apps/app/CLAUDE.md` (Clean Architecture), `apps/app/.claude/skills/flutter-clean-architecture/SKILL.md`, `apps/app/.claude/rules/ui.md` · code `apps/app/lib/domain/`, `apps/app/lib/data/`, `apps/app/lib/presentation/`

## Decision
- Controllers sit next to their screen and call services, never repositories.
- Repository interfaces live in `apps/app/lib/domain/repository_interfaces`, implementations in `apps/app/lib/data/repositories/<kind>`.
- Entities are Freezed classes in `apps/app/lib/domain/<entity>`.
- Widgets never import a Firebase SDK.
- Written exception: domain entities import the timestamp converter from `apps/app/lib/data/helpers`.

## Consequences
- More files per feature; each layer can be tested on its own, and a data source can be swapped by writing a new repository.

---
name: velora-repository-maintenance
description: Review and safely organize the VELORA repository, improve maintainability, simplify folder structures, detect unused files and duplicated code, and perform behavior-preserving refactoring.
---

# VELORA Repository Maintenance

## Principles

- Follow AGENTS.md and the canonical project documents.
- Prioritize functionality, KISS and maintainability.
- Preserve all existing application behavior.
- Prefer the simplest practical folder structure.
- Avoid unnecessary architectural abstractions.
- Do not reduce file count merely for appearance.

## Repository Review

- Inspect actual source files and directory structure.
- Identify file responsibilities and dependencies.
- Check imports, exports, routes and entrypoints.
- Check dynamic references, assets and platform configuration.
- Identify duplicate code and unused imports.
- Distinguish active, legacy, fallback and generated files.
- Review frontend, backend, tests, documentation and tools.
- Identify unnecessarily large or poorly organized files.

## Organization

Prefer feature-based organization where beneficial:

- Authentication
- Workspace and business setup
- Dashboard
- Inventory and stock management
- Team and Staff invitations
- AI and Saved Recipes
- Notifications
- Settings and profile
- Shared components and core services

Retain existing platform and backend boundaries.

Do not force a complete architecture rewrite.

## Safe Refactoring

Before moving or deleting files:

- Identify all affected references.
- Check runtime and build dependencies.
- Present the proposed changes and risks.
- Obtain user approval for structural changes.

After approval:

- Work in small, coherent batches.
- Preserve public interfaces and application behavior.
- Update imports, exports and configuration references.
- Keep related tests alongside the approved structure.
- Verify each affected functionality before continuing.

Never delete a file solely because a static search finds no imports.

## Protected Components

Preserve:

- Firebase Authentication.
- Canonical business membership.
- Firestore Rules and transactions.
- Stock and activity history consistency.
- Operation receipts and recovery journals.
- Limited Offline Mode.
- REST rollback mechanisms.
- Cloudflare Worker routes and bindings.
- Brevo and Groq integration.
- Android, Tablet and Web feature parity.
- Existing database schema and business isolation.

Do not expose credentials or inspect secret values.

## Verification

- Establish the relevant baseline before refactoring.
- Run Dart or Flutter static analysis where applicable.
- Run focused tests for affected functionality.
- Check broken imports and missing references.
- Verify backend module resolution when affected.
- Verify Android and Web builds after structural migrations.
- Do not repeatedly run unrelated tests for trivial changes.
- Distinguish local verification from REAL acceptance.

## Restrictions

- No production deployment without approval.
- No Firebase Emulator or Cloud Functions.
- No billing activation.
- No unnecessary dependencies.
- No database restructuring.
- No feature removal without explicit approval.
- No Git staging, commit, push, reset or stash.
- Preserve all existing user changes and recovery evidence.

## Final Report

Report:

- Structural problems identified.
- Proposed or completed folder organization.
- Files moved, renamed or removed.
- Updated references.
- Verification results.
- Remaining risks and unresolved files.
- Confirmation of preserved functionality.

Update existing canonical documentation only when necessary.

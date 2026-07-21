# Developer Tasks Mapping

This document outlines the modular project structure and assigns responsibilities to different developers to enable parallel development without conflicts.

## Project Structure Overview

The project has been refactored into independent sections and a shared module.

- `/lib/shared/`: Core infrastructure, services, and reusable components.
- `/lib/section_auth/`: Authentication logic and controllers.
- `/lib/section_profile/`: User profile management and personal settings.
- `/lib/section_transactions/`: Core dashboard, transaction logic, and search.
- `/lib/section_settings/`: Configuration of Categories and Types.

---

## Developer Assignments

### 1. Developer A: Core & Infrastructure (Shared)
- **Assigned Folders:** `/lib/shared/`
- **Responsibilities:**
  - **Database Schema:** Maintaining `database_service.dart`.
  - **Theming:** Managing `app_theme.dart` and `theme_controller.dart`.
  - **Utilities:** Global helper functions and common services (e.g., Excel Export).
  - **Global Widgets:** Maintaining core UI components used by all sections.

### 2. Developer B: Security & Identity (Auth/Profile)
- **Assigned Folders:** `/lib/section_auth/`, `/lib/section_profile/`
- **Responsibilities:**
  - **Auth Logic:** Role-based access control (RBAC) in `auth_controller.dart`.
  - **Profile UI:** Developing and maintaining the `UserProfileScreen`.
  - **API Integration:** Handling identity providers and user data sync.

### 3. Developer C: Core Operations (Transactions/Dashboard)
- **Assigned Folders:** `/lib/section_transactions/`
- **Responsibilities:**
  - **Dashboard:** Maintaining `HomeScreen` and its widgets.
  - **Transaction Logic:** CRUD operations for transactions in `transactions_controller.dart`.
  - **Search:** Implementing and optimizing the transaction search functionality.

### 4. Developer D: Data Configuration (Settings/Setup)
- **Assigned Folders:** `/lib/section_settings/`
- **Responsibilities:**
  - **Category Management:** Logic and UI for financial categories.
  - **Type Management:** Logic and UI for account/transaction types.
  - **State Management:** Ensuring Category/Type updates propagate correctly.

---

## Git Workflow for Collaboration

To ensure safe parallel development, follow these instructions:

### Branching Strategy
- Each developer works on a dedicated feature branch:
  - `feature/auth`
  - `feature/dashboard`
  - `feature/settings`
- **Base Branch:** `main` (or `develop`)

### Using Git Worktrees
If you need to check out multiple branches simultaneously for testing or comparison:
```bash
# Add a new worktree for a specific section
git worktree add ../CleanCode_Auth feature/auth
git worktree add ../CleanCode_Settings feature/settings
```

### Merging & Testing
1. **Local Testing:** Perform full testing within your section.
2. **Modular Imports:** **CRITICAL:** Do not cross-reference other sections directly. Always use the `/lib/shared/` module for shared constants or models.
3. **Pull Request:** Submit PR to `main`.
4. **Integration Testing:** Once merged, run full app analysis:
   ```bash
   flutter analyze
   flutter test
   ```

---

## Safeguards
- **Modular Imports:** If `Section A` needs something from `Section B`, consider if that item belongs in `/lib/shared/`.
- **Dependency Injection:** Use a global locator or provider to access controllers across sections without tight coupling.

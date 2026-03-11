# CS356 Project

## Overview

This is a Flutter memo companion that keeps user-stored thoughts, lets users summon AI summaries, and manages platform API keys via a local SQLite database.

## Entry point

`main.dart` simply launches `MyApp`, which wraps the `LoginScreen` inside a `MaterialApp` with a blue theme.

## Persistence

`database_helper.dart` lazily opens a single `app_database.db` instance, creates the `users`, `memos`, `platforms`, `models`, and `user_api_keys` tables, and seeds the platform/model catalog that powers the AI experience.

## Models

- `UserModel` mirrors the `users` table and exposes a `toMap()` helper for persistence.
- `Memo` maps to the `memos` table and timestamps each memo before saving.

## Screens and Flow

1. `LoginScreen` validates credentials against the `users` table and navigates to `DashboardScreen` when authentication succeeds. It also links to registration.
2. `RegisterScreen` enforces unique lowercase names/emails before writing new `users` rows and notifies the caller via snackbars.
3. `DashboardScreen` loads the current user's memos, displays them as checkboxes, and exposes FABs to add memos (`MemoScreen`) or query the AI (`AiScreen`).
4. `MemoScreen` captures memo text, persists it tied to the active user, and returns a `true` flag so the dashboard reloads.
5. `AiScreen` groups the selected memos by date, fetches platform/model metadata (with availability) from the database, and calls OpenAI/OpenRouter/DeepSeek using the stored user API key. Responses and errors are shown in a scrollable container.
6. `UserProfileScreen` displays the authenticated user's name/email and routes to `UserProfileSettingScreen` if the user wants to edit settings.
7. `UserProfileSettingScreen` lets the user rename/update their email (guarded with uniqueness checks) and manage platform API keys. Each key is editable via a toggle and saves back to `user_api_keys` after confirming via password input.

## Navigation highlights

- Login/Register -> Dashboard.
- Dashboard FABs to create memos or analyze selections with AI.
- Drawer-like profile/settings access through the profile button in the app bar.

All screens rely on `DatabaseHelper.instance.database` to stay in sync with the shared SQLite store.

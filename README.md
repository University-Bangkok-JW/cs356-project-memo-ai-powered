# CS356 Project

## Overview

This is a Flutter memo companion that keeps user-stored thoughts, lets users summon AI summaries, and manages platform API keys via a local SQLite database.

## Entry point

`main.dart` simply launches `MyApp`, which wraps the `LoginScreen` inside a `MaterialApp` with a blue theme.

## Persistence

`database_helper.dart` lazily opens a single `app_database.db` instance, creates the `users`, `memos`, `platforms`, `models`, and `user_api_keys` tables, and seeds the platform/model catalog that powers the AI experience. New memo rows now capture both the creation timestamp and an optional `date_target` so AI queries can distinguish between when a memo was written and when it refers to future plans.

## Models

- `UserModel` mirrors the `users` table and exposes a `toMap()` helper for persistence.
- `Memo` maps to the `memos` table and timestamps each memo before saving.

## Screens and Flow

1. `LoginScreen` validates credentials against the `users` table and navigates to `DashboardScreen` when authentication succeeds. It also links to registration.
2. `RegisterScreen` enforces unique lowercase names/emails before writing new `users` rows and notifies the caller via snackbars.
3. `DashboardScreen` loads the current user's memos, displays them as checkboxes, and exposes FABs to add memos (`MemoScreen`) or query the AI (`AiScreen`).
4. `MemoScreen` now lets users attach a `Target Date` before saving so that AI-based schedule queries differentiate plans from notes.
5. `AiScreen` groups the selected memos by date, fetches platform/model metadata (with availability) from the database, and calls OpenAI/OpenRouter/DeepSeek using the stored user API key. Responses and errors are shown in a scrollable container.
6. `UserProfileScreen` displays the authenticated user's name/email and routes to `UserProfileSettingScreen` if the user wants to edit settings.
7. `UserProfileSettingScreen` lets the user rename/update their email (guarded with uniqueness checks) and manage platform API keys. Each key is editable via a toggle and saves back to `user_api_keys` after confirming via password input.

## Navigation highlights

- Login/Register -> Dashboard.
- Dashboard FABs to create memos or analyze selections with AI.
- Drawer-like profile/settings access through the profile button in the app bar.

All screens rely on `DatabaseHelper.instance.database` to stay in sync with the shared SQLite store.

## AI Function Calling

`lib/ai_tools.dart` defines the AI function calling contract so the app can share structured data with OpenAI-style agents. The dispatcher exposes three callable tools:

- `get_user_schedule(start_date, end_date)`: fetches memos ordered by `date_target`, ideal for queries about upcoming plans.
- `get_written_memos(start_date, end_date)`: returns notes filtered by when they were created, useful for recalling past entries.
- `get_all_memos()`: safely leaks the last 100 memos sorted newest to oldest to fulfill broad requests (strictly guarded by the agent).

The AiScreen orchestrates the two-phase interaction: it first queries the agent, then executes the returned function calls through `AiTools.executeToolCall()` before sending the tool outputs back to the agent for summarization. `AiTools` also caps the `get_all_memos` results to avoid overwhelming tokens and gracefully handles empty results with human-friendly messages.

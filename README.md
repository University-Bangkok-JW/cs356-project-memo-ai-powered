# CS356 Project

## Overview

This is a Flutter memo companion that keeps user-stored thoughts, lets users summon AI summaries, and manages platform API keys via a local SQLite database, with added support for Cloud API authentication and synchronization.

## Entry point

`main.dart` initializes `SharedPreferences` to manage a 30-day login session. It launches `MyApp`, which configures a glassmorphism theme (transparent backgrounds, gradients, and blurs) and routes users to either the `DashboardScreen` or `LoginScreen` based on their session state.

## Persistence

`database_helper.dart` lazily opens a single `app_database.db` instance, creates the `users`, `memos`, `platforms`, `models`, and `user_api_keys` tables, and seeds the platform/model catalog that powers the AI experience. New memo rows capture both the creation timestamp and an optional `date_target` so AI queries can distinguish between when a memo was written and when it refers to future plans.

## Models

- `UserModel` mirrors the `users` table and exposes a `toMap()` helper for persistence.
- `Memo` maps to the `memos` table and timestamps each memo before saving.

## Screens and Flow

1. `LoginScreen` attempts to authenticate via a Cloud API (`cs356.azurewebsites.net`). If successful, it syncs the profile locally. It gracefully falls back to local SQLite authentication if offline or if the API is unreachable.
2. `RegisterScreen` registers users via the Cloud API, falling back to local SQLite offline registration. It enforces unique lowercase names and emails.
3. `DashboardScreen` loads the current user's memos using infinite scrolling (pagination) and displays them in glass-styled list tiles. It exposes FABs to add memos (`MemoScreen`) or query the AI (`AiScreen`).
4. `MemoScreen` lets users attach a `Target Date` before saving so that AI-based schedule queries differentiate plans from notes. It handles both creating new memos and editing existing ones.
5. `AiScreen` pre-loads upcoming schedules into the system context, dynamically generates suggested prompts from the AI, and orchestrates requests to OpenAI/OpenRouter/DeepSeek using the stored user API keys.
6. `UserProfileScreen` displays the authenticated user's name/email and routes to `UserProfileSettingScreen` if the user wants to edit settings.
7. `UserProfileSettingScreen` lets the user rename/update their email (guarded with uniqueness checks) and manage platform API keys. Each key is editable via a toggle and saves back to `user_api_keys` after confirming via password input (which verifies against the Cloud API for managed accounts or local SQLite hashes).

## Navigation highlights

- Login/Register -> Dashboard.
- Dashboard FABs to create memos or analyze selections with AI.
- Drawer-like profile/settings access through the profile button in the app bar.

All screens rely on `DatabaseHelper.instance.database` to stay in sync with the shared SQLite store.

## AI Function Calling

`lib/ai_tools.dart` defines the AI function calling contract so the app can share structured data with OpenAI-style agents. The dispatcher exposes four callable tools:

- `get_user_schedule(start_date, end_date)`: fetches memos ordered by `date_target`, ideal for queries about upcoming plans.
- `get_written_memos(start_date, end_date)`: returns notes filtered by when they were created, useful for recalling past entries.
- `get_memos_for_dates(dates)`: fetches memos written on the exact array of dates provided.
- `get_all_memos()`: safely leaks the last 100 memos sorted newest to oldest to fulfill broad requests (strictly guarded by the agent).

The `AiScreen` orchestrates the two-phase interaction: it first queries the agent, then executes the returned function calls through `AiTools.executeToolCall()` before sending the tool outputs back to the agent for summarization. `AiTools` also caps the `get_all_memos` results to avoid overwhelming tokens and gracefully handles empty results with human-friendly messages.

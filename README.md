# Fintracker

Fintracker is a Flutter-based personal finance and account-tracking app for Android. It helps users record money movements between categories, manage their financial categories and types, and review their balances over time. Also this app is inspired by appsheet no code app model and most of this app code has been written by ai agents as per my vision.

## What this app does

- Track personal finance transactions between categories and accounts
- Organize financial categories and types
- Keep a local database of transactions so data stays on device
- Generate PDF reports for categories and types
- Export data to Excel and share exported files
- Support light/dark theming and app settings persistence

## For contributors

If you are contributing to this project, the main areas to understand are:

- This is a `Android based app`
- Use my sample excel file `Sample_data.xlsx` for Excel import to the app
- Always use `beta branch` to make any changes for merging or raising PR
- This app has two flavors, prod and beta, use `--flavor beta` with all flutter commands
    - For eg. `flutter run --flavor beta` or `flutter build apk --flavor beta`
- The Flutter UI in `lib/ui/` for screens, widgets, and user flows
- The data and persistence layers in `lib/controllers/` and `lib/models/`
- Reporting and export logic in `lib/services/`

If you are adding a new feature, try to keep it aligned with the existing local-first workflow and the current transaction/category model.

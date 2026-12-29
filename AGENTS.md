# Agent Notes

## Verification

- Run the full test suite: `flutter test`
- Run static analysis: `flutter analyze`
- Refresh generated code: `dart run build_runner build --delete-conflicting-outputs`
- Generate localizations: `flutter gen-l10n`

# Rules

1. When writing new code, no matter how minimal, write tests for it. We need 100% test coverage in this entire code base. For doc changes, e.g. .md or pubspec files, no tests are needed. Only actual code needs tests.
2. Indicate what Provider/App and LLM were used when opening a merge request in the body.
3. DO NOT RUN THE APP. The user will do it. Not you

# PTE Expert

An AI-assisted preparation platform for PTE Academic. It has two separate experiences:

- **Examination Mode:** realistic timed simulation, no feedback during the test.
- **Personal Teacher Mode:** unlimited practice with diagnostics and explanations.

> Scores produced by this project are **unofficial estimates**. They are not Pearson
> scores. PTE and PTE Academic are trademarks of Pearson. This project is not affiliated
> with Pearson.

## Repository layout

```
docs/                 Design docs. Start at docs/README.md
packages/pte_core/    Pure Dart: task specs, published scoring rules, form validation, exam engine
apps/pte_app/         Flutter student app (Android / iOS / Web)
```

## Development

Requires Flutter **3.41.6** stable (Dart 3.11). CI is pinned to this version. Upgrade it deliberately, and in one place.

```bash
# shared domain package
cd packages/pte_core && dart pub get && dart test

# student app
cd apps/pte_app && flutter pub get && flutter test
flutter run -d chrome          # or an Android/iOS device
```

## Status

See [docs/08-phase1-report.md](docs/08-phase1-report.md) for what is built, what is
tested and what is still open.

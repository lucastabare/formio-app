# formio-app

App Android (Flutter) de Formio. Consume `formio-api`; el contrato y la documentación completa
están en `docs.md` del repo `formio-api` (sección "App Android").

## Correr en desarrollo

La URL de la API y la API key entran solo por `--dart-define`; no hay secrets en el repo.

```bash
cp env.example.json env.local.json   # completar valores (env.local.json está en .gitignore)
flutter run --dart-define-from-file=env.local.json
```

o directamente:

```bash
flutter run --dart-define=API_URL=https://... --dart-define=FORMIO_API_KEY=...
```

## Calidad

```bash
flutter analyze
flutter test
```

## APK

Cada push a `main` corre `.github/workflows/android-apk.yml`: analyze + tests + APK release firmado,
publicado como artifact `formio-<versionName>-<run_number>.apk`.

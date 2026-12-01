# Contributing

Thanks for your interest in improving this repository! Issues and pull requests
are welcome.

## Layout

This is a [pub workspace](https://dart.dev/tools/pub/workspaces) with one
directory per published package:

| Package | Directory |
|---|---|
| `store_scope` | [`packages/store_scope`](packages/store_scope) |
| `listenable_kit` | [`packages/listenable_kit`](packages/listenable_kit) |
| `ui_state_kit` | [`packages/ui_state_kit`](packages/ui_state_kit) |

The packages don't depend on each other; each can be used on its own.

## Development setup

```bash
git clone https://github.com/z-chu/store_scope
cd store_scope
flutter pub get   # resolves every package and example at once
```

## Running checks

From the repository root:

```bash
dart format .
flutter analyze
for dir in packages/*/ packages/*/example/; do [ -d "$dir/test" ] && (cd "$dir" && flutter test); done
```

store_scope also has on-device integration tests (real device or emulator):

```bash
cd packages/store_scope/example
flutter test integration_test -d <device-id>
```

Please keep every suite green, and add a test for any behaviour change.

## Pull requests

- Keep each package focused. store_scope is a DI + lifecycle container and stays
  reactivity-agnostic; reactive helpers belong in `listenable_kit`, async state
  in `ui_state_kit`, and app-specific glue in user code.
- Match the surrounding code style; run `dart format .` before committing.
- Use the package name as the commit scope, e.g. `feat(listenable_kit): ...`.
  Repository-wide changes use `ci:` / `chore:` without a scope.
- Each package is versioned on its own. Update that package's `CHANGELOG.md`,
  and bump the version in its `pubspec.yaml` following
  [semantic versioning](https://dart.dev/tools/pub/versioning) (pre-1.0:
  breaking changes bump the minor).
- Update the README(s) and dartdoc when you change public API. Documented code
  must compile — don't reference APIs that don't exist.

## Reporting issues

Include the package name and version, Flutter/Dart version (`flutter --version`),
and a minimal reproduction where possible.

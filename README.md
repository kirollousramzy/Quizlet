# Quiz Arena

A competitive Flutter trivia game for CSE 431 / CSE 442 Mobile Programming:
solo, pass-and-play, friend challenges, custom question packs and leaderboards.

## Running the app

```bash
flutter pub get
flutter run --dart-define=TRIVIA_ENV=dev   # or prod
```

## Question source

Live quiz questions come from the [Open Trivia Database](https://opentdb.com/)
under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

## Running the tests

All tests (unit, widget and integration) run with one command and write
their results to `test_logs/`:

```bash
./scripts/run_all_tests.sh        # Linux / macOS
scripts\run_all_tests.cmd         # Windows command prompt
```

See [`scripts/README.md`](scripts/README.md) for the requirements and
options, and [`docs/test_cases.md`](docs/test_cases.md) for the list of
test cases. To run only part of them:

```bash
flutter test test                          # unit + widget tests, no device
flutter test integration_test -d <device>  # integration tests on a device
```

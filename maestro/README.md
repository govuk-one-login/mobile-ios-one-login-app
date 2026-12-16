# Maestro UI tests

End-to-end UI tests for the OneLogin app. They run against the Debug build of the **OneLoginBuild**
scheme (`uk.gov.onelogin.build`). There is no mock server, so the app talks to the real build
environment.

Flows live in [flows](flows).

## Running locally

1. Install the runner

   Install [maestro-runner](https://devicelab.dev/open-source/maestro-runner) with its installer,
   which includes the iOS drivers:

   ```sh
   curl -fsSL https://open.devicelab.dev/install/maestro-runner | bash -s -- --version 1.1.31
   ```

2. Build the app and unzip

   ```sh
   bundle exec fastlane buildForTesting scheme:"OneLoginBuild" configuration:"Debug"
   ```

   Building locally needs the Firebase and ReadID set up described in
   [docs/running-the-code.md](../docs/running-the-code.md). Alternatively, download an
   appropriate `build_products.zip` artifact from a GitHub workflow run.

   Unzip `build_products.zip` into `fastlane/test_output/`.

3. Run the flows

   ```sh
   maestro-runner --platform ios --app-file "<path-to>/OneLogin.app" test maestro/flows
   ```

## Reports and recordings

`scripts-configs/run_maestro_tests.sh` boots a simulator and runs the flows with
[maestro-runner](https://github.com/devicelab-dev/maestro-runner), which runs the same flows and
is what the pipeline uses.

```bash
./scripts-configs/run_maestro_tests.sh
```

It writes an HTML report, a JUnit report and a screen recording of each flow to
`fastlane/test_output/maestro`. In CI these are uploaded as the `maestro-reports` artifact. The CI
job is informational only, so a failure does not block merging.

Set `MAESTRO_VIDEO` to `on-failure` to keep recordings only for flows that fail, or `never` to
turn recording off.

## Writing flows

- Start each flow with `clearState` set to `true` so that it does not depend on state left by
  a previous run.
- On a fresh install the analytics consent screen is shown before the welcome screen. Accept it
  if it is visible, for example:
  ```yaml
  - launchApp:
      clearState: true
  - runFlow:
      when:
        visible: "Share analytics"
      commands:
        - tapOn: "Share analytics"
  ```
- Flows that go past the welcome screen may need a Firebase App Check token. The XCUITests pass
  it as the `FIRAAppCheckDebugToken` environment variable.
- Wait with `extendedWaitUntil` rather than a fixed delay.
- `maestro-runner --find-timeout 3000` makes a wrong selector fail fast.
- `maestro-runner hierarchy` prints what is on screen.
- `maestro-runner lint maestro/flows` checks syntax.

## Troubleshooting

- `maestro-runner was not found on the path`: install it using the steps in `Running locally`,
  then restart your shell.
- `no prebuilt agent at .../drivers/ios/...`: the maestro-runner on your path has no drivers.
  Reinstall it using the steps in `Running locally`.
- `OneLogin.app was not found`: build the app (step 2) or pass a correct path.
- `No available simulator matches TEST_DEVICE`: list devices with
  `xcrun simctl list devices available` and set `TEST_DEVICE`, for example
  `TEST_DEVICE="iPhone 17 (26.5)"`.
- Run `maestro-runner doctor` to check the machine setup.

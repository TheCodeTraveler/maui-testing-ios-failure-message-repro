# Microsoft.Maui.Testing on iOS: a failed test shows only "Test failed"

`dotnet test` on an iOS simulator shows `Test failed` for a failed test, without the assertion message or the stack trace.
Mac Catalyst shows both for the same test.

Issue: https://github.com/dotnet/maui-labs/issues/1133

## Run it

With .NET SDK 11.0.100, workload set 11.0.101.1 (`dotnet workload install maui-ios maui-maccatalyst`), Xcode 27.2 and a booted iOS simulator:

```bash
dotnet test -f net11.0-ios --device <simulator id>
```

**Expected:**

```
failed Fails
  Assertion failed.
  Repro: this message should be in the output.
```

**Actual:**

```
failed Fails
  Test failed
```

## What is here

- `dotnet new mauitest` from Microsoft.Maui.Testing.Templates 0.1.0-preview.19.26623.4, trimmed to iOS and Mac Catalyst.
  .NET MAUI is pinned to 11.0.20, because the template's default version doesn't restore.
- `Test1.cs`: the template's test and one that fails.
- `fix.patch`: the attempt at a workaround.
- `repro.sh`: the three jobs of [the workflow](.github/workflows/repro.yml).
  - `bug` passes while iOS shows only "Test failed".
  - `control` shows the message on Mac Catalyst.
  - `workaround` applies the patch and expects the message on iOS. Only a manual run of the workflow runs it.

## An attempt at a workaround

`fix.patch` adds a `ProcessExit` handler to `MauiProgram.cs`.
It writes the line `TEST_RESULT: resultsPath=<path of the TRX report>` to standard output, so that the iOS test launcher reads the report.

Don't rely on it. It shows the message on a local Mac (macOS 27.2.1), but [did not on a GitHub runner](https://github.com/TheCodeTraveler/maui-testing-ios-failure-message-repro/actions/runs/53105306574/job/164447056640) (macOS 27.0.1), and we don't know why yet.

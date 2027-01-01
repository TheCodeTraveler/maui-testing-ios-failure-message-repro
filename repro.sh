#!/usr/bin/env bash
# usage: ./repro.sh <bug|workaround> <simulator id>
#        ./repro.sh control
set -uo pipefail
cd "$(dirname "$0")" || exit
job=$1
udid=${2:-}
mkdir -p logs

# After a crash, macOS asks whether to reopen windows, and the next start of the app waits for an answer.
defaults write com.companyname.repro ApplePersistenceIgnoreState -bool YES

log="logs/$job.log"
unexpected=0
message="Repro: this message should be in the output."

run() {
	dotnet test "$@" > "$log" 2>&1
	code=$?
	# On a GitHub runner the SDK colors its output, and the codes would hide words from the checks.
	LC_ALL=C sed $'s/\033\\[[0-9;]*m//g' "$log" > "$log.plain" && mv "$log.plain" "$log"
	echo "dotnet test $* => exit code $code"
	grep -a -A3 -E '^ *failed Fails' "$log" | head -n 8
	grep -aE '^  (total|failed|succeeded):' "$log"
}

# expect <description> <command>...
expect() {
	local description=$1
	shift
	if "$@"; then
		echo "  ok: $description"
	else
		echo "  NOT AS EXPECTED: $description"
		tail -n 60 "$log"
		unexpected=1
	fi
}

exited_with() { [ "$code" -eq "$1" ]; }
printed() { grep -aqF -- "$1" "$log"; }
did_not_print() { ! printed "$1"; }

case $job in
	bug)
		run -f net11.0-ios --device "$udid"
		expect "the test failed" exited_with 2
		expect "the failure says only 'Test failed'" printed "Test failed"
		expect "the message is missing" did_not_print "$message"
		;;
	control)
		# The same project and test on Mac Catalyst.
		run -f net11.0-maccatalyst
		expect "the test failed" exited_with 2
		expect "the message is shown" printed "$message"
		;;
	workaround)
		cp MauiProgram.cs logs/MauiProgram.cs.original
		trap 'cp logs/MauiProgram.cs.original MauiProgram.cs' EXIT
		patch -p1 < fix.patch || exit 1
		run -f net11.0-ios --device "$udid"
		expect "the test failed" exited_with 2
		expect "the message is shown" printed "$message"
		# It has not worked on a GitHub runner. These are the lines that the test launcher had to read.
		if ! printed "$message"; then
			xcrun simctl launch --console --terminate-running-process "$udid" com.companyname.repro > logs/app.out 2> logs/app.err
			echo "--- standard output of the app"
			cat logs/app.out
			echo "--- related lines on standard error"
			grep -aE 'TEST_RESULT|TRX report|Unhandled|Exception' logs/app.err
		fi
		;;
	*)
		echo "unknown job: $job"
		exit 64
		;;
esac

exit $unexpected

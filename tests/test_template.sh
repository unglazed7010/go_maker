#!/usr/bin/env bash
# Validates that the generated main_test.go template is correct.
# Generates both source files in a temp dir and runs two scenarios:
#   1. correct output  -> test must PASS
#   2. wrong output    -> test must FAIL (catches regressions in error handling)
set -euo pipefail

GO=${GO:-go}
if ! command -v "$GO" >/dev/null 2>&1; then
    echo "SKIP: go not found in PATH"
    exit 0
fi

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

cd "$TMPDIR"
"$GO" mod init template_test_project >/dev/null 2>&1

cat > main.go << 'GOEOF'
package main

import "fmt"

func main() {
    fmt.Println("Hello, World!")
}
GOEOF

cat > main_test.go << 'GOEOF'
package main

import (
    "bytes"
    "io"
    "os"
    "testing"
)

func TestMainProgram(t *testing.T) {
    r, w, err := os.Pipe()
    if err != nil {
        t.Fatalf("os.Pipe() failed: %v", err)
    }
    stdout := os.Stdout
    os.Stdout = w
    defer func() { os.Stdout = stdout }()

    main()

    w.Close()
    var buf bytes.Buffer
    if _, err := io.Copy(&buf, r); err != nil {
        t.Fatalf("reading captured output failed: %v", err)
    }
    r.Close()

    expected := "Hello, World!\n"
    actual := buf.String()
    if actual != expected {
        t.Errorf("Expected %q but got %q", expected, actual)
    }
}
GOEOF

echo "--- scenario 1: correct output -> PASS ---"
"$GO" test ./... -v 2>&1 || { echo "FAIL: expected test suite to pass with correct output"; exit 1; }

echo "--- scenario 2: wrong output -> test must catch it ---"
cat > main.go << 'GOEOF'
package main

import "fmt"

func main() {
    fmt.Println("Wrong output")
}
GOEOF

if "$GO" test ./... 2>&1 | grep -q "PASS"; then
    echo "FAIL: test suite passed when it should have caught wrong output"
    exit 1
fi
echo "PASS: wrong output correctly detected by test"

echo ""
echo "All template tests passed."

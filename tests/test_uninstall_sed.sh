#!/usr/bin/env bash
# Verifies that the uninstall sed only removes the PATH line added by `make install`,
# not unrelated user lines that happen to contain "go/bin".
set -euo pipefail

GO_INSTALL_DIR=/usr/local

TMPFILE=$(mktemp)
trap 'rm -f "$TMPFILE"' EXIT

# Populate a fake .bashrc with:
#   1. the exact line `make install` appends
#   2. a user line that the old broad sed would wrongly delete
#   3. an unrelated line
cat > "$TMPFILE" << 'EOF'
export PATH=${PATH}:/usr/local/go/bin
export PATH=/home/user/myproject-go/bin:$PATH
export GOPATH=/home/user/go
EOF

echo "--- before ---"
cat "$TMPFILE"

# Run the fixed sed (mirrors the Makefile recipe after the fix)
sed -i "\|export PATH=\${PATH}:${GO_INSTALL_DIR}/go/bin|d" "$TMPFILE"

echo "--- after ---"
cat "$TMPFILE"

# Line 1 (the install line) must be gone
if grep -qF 'export PATH=${PATH}:/usr/local/go/bin' "$TMPFILE"; then
    echo "FAIL: install PATH line was not removed"
    exit 1
fi

# Line 2 (user's unrelated go/bin entry) must survive
if ! grep -qF 'export PATH=/home/user/myproject-go/bin:$PATH' "$TMPFILE"; then
    echo "FAIL: user PATH line was wrongly deleted"
    exit 1
fi

# Line 3 (unrelated GOPATH line) must survive
if ! grep -qF 'export GOPATH=/home/user/go' "$TMPFILE"; then
    echo "FAIL: GOPATH line was wrongly deleted"
    exit 1
fi

echo "PASS: only the install-managed PATH line was removed"

// Package swiftscan inventories Swift source through the swift-scanner tool
// (tools/swift-scanner), which parses with SwiftSyntax. Go can't parse Swift, so the
// scanner is a separate binary; this package finds it, runs it and checks its output.
package swiftscan

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
)

var ErrNotDirectory = errors.New("path must be a directory")

// Inventory is the scanner's JSON, passed through unchanged for conftest (policy/swift).
type Inventory = json.RawMessage

// Scan inventories every Swift file under dir.
func Scan(dir string) (Inventory, error) {
	abs, err := filepath.Abs(dir)
	if err != nil {
		return nil, fmt.Errorf("resolve path: %w", err)
	}
	info, err := os.Stat(abs)
	if err != nil {
		return nil, fmt.Errorf("%s: %w", dir, err)
	}
	if !info.IsDir() {
		return nil, fmt.Errorf("%s: %w", dir, ErrNotDirectory)
	}

	out, err := runScanner(abs)
	if err != nil {
		return nil, err
	}
	if !json.Valid(out) {
		return nil, fmt.Errorf("swift-scanner output is not JSON")
	}
	return Inventory(out), nil
}

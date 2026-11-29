package swiftscan

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
)

const scannerBinary = "swift-scanner"

// findScanner locates the swift-scanner binary: $CODESTRUCTURE_SWIFT_SCANNER, then next to
// this executable (or in its bin/), then PATH.
func findScanner() (string, error) {
	if env := os.Getenv("CODESTRUCTURE_SWIFT_SCANNER"); env != "" {
		if _, err := os.Stat(env); err == nil {
			return env, nil
		}
		return "", fmt.Errorf("CODESTRUCTURE_SWIFT_SCANNER set to %s but file not found", env)
	}

	if self, err := os.Executable(); err == nil {
		dir := filepath.Dir(self)
		for _, candidate := range []string{filepath.Join(dir, scannerBinary), filepath.Join(dir, "bin", scannerBinary)} {
			if _, err := os.Stat(candidate); err == nil {
				return candidate, nil
			}
		}
	}

	if path, err := exec.LookPath(scannerBinary); err == nil {
		return path, nil
	}

	return "", fmt.Errorf("%s not found: build it with 'make build-swift' or set CODESTRUCTURE_SWIFT_SCANNER", scannerBinary)
}

func runScanner(dir string) ([]byte, error) {
	scanner, err := findScanner()
	if err != nil {
		return nil, err
	}

	cmd := exec.Command(scanner, dir)
	cmd.Stderr = os.Stderr
	out, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("swift-scanner failed: %w", err)
	}
	return out, nil
}

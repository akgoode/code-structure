package swiftscan

import (
	"errors"
	"os"
	"path/filepath"
	"testing"
)

func TestScanRejectsAFile(t *testing.T) {
	f := filepath.Join(t.TempDir(), "a.swift")
	if err := os.WriteFile(f, []byte("let a = 1\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if _, err := Scan(f); !errors.Is(err, ErrNotDirectory) {
		t.Fatalf("want ErrNotDirectory, got %v", err)
	}
}

func TestScanReportsAMissingScanner(t *testing.T) {
	t.Setenv("CODESTRUCTURE_SWIFT_SCANNER", filepath.Join(t.TempDir(), "nope"))
	if _, err := Scan(t.TempDir()); err == nil {
		t.Fatal("want an error when the scanner binary is missing")
	}
}

func TestScanPassesThroughScannerJSON(t *testing.T) {
	fake := filepath.Join(t.TempDir(), "swift-scanner")
	script := "#!/bin/sh\necho '{\"language\":\"swift\",\"root\":\"'\"$1\"'\",\"files\":[]}'\n"
	if err := os.WriteFile(fake, []byte(script), 0o755); err != nil {
		t.Fatal(err)
	}
	t.Setenv("CODESTRUCTURE_SWIFT_SCANNER", fake)
	out, err := Scan(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	if string(out[:20]) != `{"language":"swift",` {
		t.Fatalf("unexpected output: %s", out)
	}
}

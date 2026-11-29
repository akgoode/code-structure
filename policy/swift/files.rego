package main

import rego.v1

# METADATA
# title: File too long
# description: >-
#   More than 500 lines of code (blank and comment lines not counted). A file this size
#   holds several concepts, and finding anything in it takes search, not reading. Split it
#   so each file is one concept, named for that concept.
violation_file_too_long contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-FILE-001")
	file.code_lines > 500
	obj := _finding("SWIFT-FILE-001", "error", file, 1, sprintf(
		"%d lines of code (max 500). Split it by concept.",
		[file.code_lines],
	))
}

# Folders named for an architectural role rather than for what the code does.
_layer_names := {
	"controllers", "services", "managers", "helpers", "utils", "utilities",
	"models", "views", "viewmodels", "handlers", "repositories", "common", "misc",
}

# METADATA
# title: Folder named after a layer
# description: >-
#   A source folder named after an architectural role (Models, Views, Services, Helpers,
#   Utils, Managers…) groups code by what kind of thing it is, so one feature is spread
#   over every folder. Name folders after what the app does.
violation_layer_folder contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-FILE-002")
	parts := split(file.path, "/")
	some i in numbers.range(0, count(parts) - 2)
	lower(parts[i]) in _layer_names
	obj := _finding("SWIFT-FILE-002", "error", file, 1, sprintf(
		"folder '%s' is named after a layer. Name it after what the code in it does.",
		[parts[i]],
	))
}

# METADATA
# title: Test framework in production code
# description: >-
#   XCTest or Testing imported outside a test target ships test code in the app, or means
#   test helpers have leaked into production. Move it into the test target.
violation_test_import contains obj if {
	some file in _prod_files
	some imp in file.imports
	imp in {"XCTest", "Testing"}
	obj := _finding("SWIFT-FILE-003", "error", file, 1, sprintf(
		"imports %s outside a test target.",
		[imp],
	))
}

# METADATA
# title: Shared mutable state
# description: >-
#   A file-scope `var` or a stored `static var` is state anyone can change from anywhere,
#   and its value depends on what ran before. Give it an owner: a property on the object
#   that uses it, or a value passed in. Caches are the usual case; they still belong to
#   an instance whose lifetime is clear. Warning, since some are deliberate (dev switches
#   set once at launch): mark those with skip-swift-state-001 and say why.
warn_shared_mutable_state contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-STATE-001")
	some v in file.mutable_statics
	obj := _finding("SWIFT-STATE-001", "warning", file, v.line, sprintf(
		"'%s' is shared mutable state. Give it an owner instance or pass it in.",
		[_owned(v)],
	))
}

_owned(v) := v.name if v.owner == ""

_owned(v) := sprintf("%s.%s", [v.owner, v.name]) if v.owner != ""

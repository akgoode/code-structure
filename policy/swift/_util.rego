package main

import rego.v1

# Production files: tests are judged by the testing skill, not by size rules.
_prod_files contains file if {
	some file in input.files
	not file.is_test
}

# A file opts out of one rule with `// codestructure:skip-<rule id, lower case>`,
# e.g. `// codestructure:skip-swift-file-001`. Use it with a reason next to it.
_skipped(file, rule_id) if {
	sprintf("skip-%s", [lower(rule_id)]) in file.tags
}

_finding(rule_id, severity, file, line, msg) := {
	"msg": sprintf("%s: %s:%d — %s", [rule_id, file.path, line, msg]),
	"rule_id": rule_id,
	"severity": severity,
	"_loc": {"file": file.path, "line": line},
}

_where(f) := f.name if f.owner == ""

_where(f) := sprintf("%s.%s", [f.owner, f.name]) if f.owner != ""

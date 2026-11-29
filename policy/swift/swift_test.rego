package main_test

import rego.v1

import data.main

_file(overrides) := object.union(
	{
		"path": "Sources/App/File.swift", "module": "App", "is_test": false,
		"lines": 10, "code_lines": 10, "tags": [], "imports": [],
		"types": [], "funcs": [], "switches": [], "mutable_statics": [],
	},
	overrides,
)

_fn(overrides) := object.union(
	{"name": "f", "owner": "", "line": 3, "code_lines": 10, "params": 1, "cognitive": 1, "nesting": 0, "is_table": false},
	overrides,
)

_in(files) := {"language": "swift", "root": "/r", "files": files}

# SWIFT-FUNC-001

test_long_function_fails if {
	r := main.violation_function_too_long with input as _in([_file({"funcs": [_fn({"code_lines": 61})]})])
	some obj in r
	obj.rule_id == "SWIFT-FUNC-001"
	obj._loc.line == 3
}

test_function_at_limit_passes if {
	count(main.violation_function_too_long) == 0 with input as _in([_file({"funcs": [_fn({"code_lines": 60})]})])
}

test_long_lookup_table_passes if {
	count(main.violation_function_too_long) == 0 with input as _in([_file({"funcs": [_fn({"code_lines": 200, "is_table": true})]})])
}

test_tests_are_not_size_checked if {
	count(main.violation_function_too_long) == 0 with input as _in([_file({"is_test": true, "funcs": [_fn({"code_lines": 200})]})])
}

test_skip_tag_opts_a_file_out if {
	count(main.violation_function_too_long) == 0 with input as _in([_file({
		"tags": ["skip-swift-func-001"],
		"funcs": [_fn({"code_lines": 200})],
	})])
}

# SWIFT-FUNC-002 / 003 / 004

test_hard_to_follow_fails_over_25 if {
	count(main.violation_function_hard_to_follow) == 1 with input as _in([_file({"funcs": [_fn({"cognitive": 26})]})])
	count(main.violation_function_hard_to_follow) == 0 with input as _in([_file({"funcs": [_fn({"cognitive": 25})]})])
}

test_deep_nesting_fails_over_4 if {
	count(main.violation_nesting_too_deep) == 1 with input as _in([_file({"funcs": [_fn({"nesting": 5})]})])
	count(main.violation_nesting_too_deep) == 0 with input as _in([_file({"funcs": [_fn({"nesting": 4})]})])
}

test_many_params_fail_but_not_on_init if {
	count(main.violation_too_many_params) == 1 with input as _in([_file({"funcs": [_fn({"params": 8})]})])
	count(main.violation_too_many_params) == 0 with input as _in([_file({"funcs": [_fn({"name": "init", "params": 12})]})])
}

# SWIFT-CASE-001

_switch(n, body) := s if {
	cases := [c |
		some i in numbers.range(0, n - 1)
		c := {"line": 6 + i, "label": sprintf("case .c%d:", [i]), "code_lines": body, "statements": 1}
	]
	s := {"line": 5, "function": "step", "cases": cases}
}

test_long_case_in_a_real_switch_fails if {
	r := main.violation_inline_case with input as _in([_file({"switches": [_switch(3, 9)]})])
	count(r) == 3
}

test_long_case_in_a_two_way_switch_passes if {
	count(main.violation_inline_case) == 0 with input as _in([_file({"switches": [_switch(2, 20)]})])
}

test_short_cases_pass if {
	count(main.violation_inline_case) == 0 with input as _in([_file({"switches": [_switch(10, 8)]})])
}

# SWIFT-TYPE-001 / 002: a type is the sum of its extensions, across files of one module.

_type(name, kind, methods, stored) := {"name": name, "kind": kind, "line": 2, "code_lines": 10, "methods": methods, "stored_properties": stored}

test_methods_add_up_across_extensions if {
	files := [
		_file({"path": "Sources/App/World.swift", "types": [_type("World", "class", 20, 5)]}),
		_file({"path": "Sources/App/World+Combat.swift", "types": [_type("World", "extension", 21, 0)]}),
	]
	r := main.violation_type_too_many_methods with input as _in(files)
	some obj in r
	obj._loc.file == "Sources/App/World.swift"
}

test_same_name_in_another_module_is_another_type if {
	files := [
		_file({"types": [_type("World", "class", 30, 0)]}),
		_file({"path": "Sources/Other/World.swift", "module": "Other", "types": [_type("World", "extension", 30, 0)]}),
	]
	count(main.violation_type_too_many_methods) == 0 with input as _in(files)
}

test_too_much_state_fails_but_options_are_flat_by_design if {
	count(main.violation_type_too_much_state) == 1 with input as _in([_file({"types": [_type("Hero", "struct", 0, 21)]})])
	count(main.violation_type_too_much_state) == 0 with input as _in([_file({"types": [_type("GameOptions", "struct", 0, 40)]})])
}

# SWIFT-FILE-*

test_long_file_fails if {
	count(main.violation_file_too_long) == 1 with input as _in([_file({"code_lines": 501})])
	count(main.violation_file_too_long) == 0 with input as _in([_file({"code_lines": 500})])
}

test_layer_named_folder_fails if {
	count(main.violation_layer_folder) == 1 with input as _in([_file({"path": "App/Helpers/Strings.swift"})])
	count(main.violation_layer_folder) == 0 with input as _in([_file({"path": "App/Combat/Strike.swift"})])
}

test_a_file_named_like_a_layer_is_not_a_folder if {
	count(main.violation_layer_folder) == 0 with input as _in([_file({"path": "App/Utils.swift"})])
}

test_test_framework_in_production_fails if {
	count(main.violation_test_import) == 1 with input as _in([_file({"imports": ["Foundation", "XCTest"]})])
	count(main.violation_test_import) == 0 with input as _in([_file({"is_test": true, "imports": ["XCTest"]})])
}

# SWIFT-STATE-001

test_shared_mutable_state_warns if {
	r := main.warn_shared_mutable_state with input as _in([_file({"mutable_statics": [{"name": "cache", "owner": "Textures", "line": 7}]})])
	some obj in r
	obj.severity == "warning"
	contains(obj.msg, "Textures.cache")
}

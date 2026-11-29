package main

import rego.v1

# METADATA
# title: Function too long
# description: >-
#   A function over 60 lines of code (blank and comment lines not counted) is doing
#   several things at once. A reader has to hold all of it in their head to change any
#   of it. Pull each step out into a function named for what it does, so the original
#   reads as a list of those steps. Lookup tables (a body that is only a switch of
#   one-line cases) are exempt: they're long but read one line at a time.
violation_function_too_long contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-FUNC-001")
	some f in file.funcs
	not f.is_table
	f.code_lines > 60
	obj := _finding("SWIFT-FUNC-001", "error", file, f.line, sprintf(
		"%s is %d lines of code (max 60). Extract its steps into named functions.",
		[_where(f), f.code_lines],
	))
}

# METADATA
# title: Function hard to follow
# description: >-
#   Cognitive complexity over 25. Every if, loop, switch, catch, ternary and run of
#   &&/|| costs 1, plus 1 for each level it's nested in, so deeply nested branching
#   costs far more than a flat sequence. A switch costs once, however many cases.
#   Flatten with guard/early return, and move nested branches into named functions.
violation_function_hard_to_follow contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-FUNC-002")
	some f in file.funcs
	f.cognitive > 25
	obj := _finding("SWIFT-FUNC-002", "error", file, f.line, sprintf(
		"%s has cognitive complexity %d (max 25). Flatten with early returns; name the nested branches.",
		[_where(f), f.cognitive],
	))
}

# METADATA
# title: Control flow nested too deep
# description: >-
#   More than 4 levels of if/for/while/switch inside each other. By the fifth level
#   the reader has lost which conditions got them there. Invert conditions into guards,
#   or move the inner levels into a function.
violation_nesting_too_deep contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-FUNC-003")
	some f in file.funcs
	f.nesting > 4
	obj := _finding("SWIFT-FUNC-003", "error", file, f.line, sprintf(
		"%s nests control flow %d deep (max 4). Use guards or extract the inner levels.",
		[_where(f), f.nesting],
	))
}

# METADATA
# title: Too many parameters
# description: >-
#   More than 7 parameters. Argument labels make Swift calls readable up to a point, but
#   past 7 the call site is a wall of values and the parameters usually travel together.
#   Group the ones that do into a named struct. Initializers are exempt: a value type's
#   init mirrors its stored properties.
violation_too_many_params contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-FUNC-004")
	some f in file.funcs
	f.name != "init"
	f.params > 7
	obj := _finding("SWIFT-FUNC-004", "error", file, f.line, sprintf(
		"%s takes %d parameters (max 7). Group the ones that travel together into a struct.",
		[_where(f), f.params],
	))
}

# METADATA
# title: Case holds inline logic
# description: >-
#   A switch case whose body is more than 8 lines of code, in a switch with 3 or more
#   cases. The switch should read as a list of what happens in each case; a long body
#   buries the others. Move the body into a function named for what the case does and
#   call it from the case.
violation_inline_case contains obj if {
	some file in _prod_files
	not _skipped(file, "SWIFT-CASE-001")
	some s in file.switches
	count(s.cases) >= 3
	some c in s.cases
	c.code_lines > 8
	obj := _finding("SWIFT-CASE-001", "error", file, c.line, sprintf(
		"`%s` is %d lines inline%s (max 8). Move it into a named function.",
		[c.label, c.code_lines, _in_function(s)],
	))
}

_in_function(s) := "" if s.function == ""

_in_function(s) := sprintf(" in %s", [s.function]) if s.function != ""

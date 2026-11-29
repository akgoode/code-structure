package main

import rego.v1

# A type and all its extensions, per module: Swift spreads one type over many files, so the
# size of a type is the sum of every declaration of it.
_type_totals[key] := total if {
	some file in _prod_files
	some t in file.types
	t.kind != "protocol"
	key := sprintf("%s:%s", [file.module, t.name])
	decls := [d |
		some g in _prod_files
		g.module == file.module
		some d in g.types
		d.name == t.name
		d.kind != "protocol"
	]
	total := {
		"module": file.module,
		"name": t.name,
		"methods": sum([d.methods | some d in decls]),
		"stored": sum([d.stored_properties | some d in decls]),
		"decls": count(decls),
	}
}

# Where a type is declared (not extended), to anchor its finding; else its first extension.
_type_home(module, name) := [file, t] if {
	homes := [[file, t] |
		some file in _prod_files
		file.module == module
		some t in file.types
		t.name == name
		t.kind != "extension"
	]
	count(homes) > 0
	[file, t] := homes[0]
}

_type_home(module, name) := [file, t] if {
	not _declared_here(module, name)
	homes := [[file, t] |
		some file in _prod_files
		file.module == module
		some t in file.types
		t.name == name
	]
	[file, t] := homes[0]
}

_declared_here(module, name) if {
	some file in _prod_files
	file.module == module
	some t in file.types
	t.name == name
	t.kind != "extension"
}

# METADATA
# title: Type has too many methods
# description: >-
#   More than 40 methods across a type and all its extensions. Extensions spread a type
#   over files, but it is still one type that everything reaches into: every method can
#   touch all of its state, so nothing in it can be understood alone. Find the clusters
#   of methods that work on the same slice of state and give each its own type that the
#   original holds.
violation_type_too_many_methods contains obj if {
	some key, total in _type_totals
	total.methods > 40
	[file, t] := _type_home(total.module, total.name)
	not _skipped(file, "SWIFT-TYPE-001")
	obj := _finding("SWIFT-TYPE-001", "error", file, t.line, sprintf(
		"type '%s' has %d methods across %d declarations (max 40). Split its method clusters into their own types.",
		[total.name, total.methods, total.decls],
	))
}

# METADATA
# title: Type holds too much state
# description: >-
#   More than 20 stored properties. Each one multiplies the states the type can be in,
#   and every method can read or change any of them. Properties that change together
#   belong to their own type. Options/Config/Settings types are exempt: they are flat by
#   design, one field per external input.
violation_type_too_much_state contains obj if {
	some key, total in _type_totals
	total.stored > 20
	not _flat_by_design(total.name)

	[file, t] := _type_home(total.module, total.name)
	not _skipped(file, "SWIFT-TYPE-002")
	obj := _finding("SWIFT-TYPE-002", "error", file, t.line, sprintf(
		"type '%s' has %d stored properties (max 20). Group the ones that change together into their own types.",
		[total.name, total.stored],
	))
}

_flat_by_design(name) if {
	some suffix in {"Options", "Config", "Configuration", "Settings"}
	endswith(name, suffix)
}

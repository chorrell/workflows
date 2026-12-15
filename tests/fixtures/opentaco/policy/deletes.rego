# A small stand-in for a caller's policies
package main

import rego.v1

deny contains msg if {
	some rc in input.resource_changes
	"delete" in rc.change.actions
	msg := sprintf("%s would be deleted or replaced.", [rc.address])
}

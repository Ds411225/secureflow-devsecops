# Policy-as-code (OPA/Conftest) gate executed in CI before any deploy.
package main

import rego.v1

workload_kinds := {"Deployment", "StatefulSet", "DaemonSet", "Job"}

containers contains c if {
	workload_kinds[input.kind]
	some c in input.spec.template.spec.containers
}

pod_spec := input.spec.template.spec if workload_kinds[input.kind]

deny contains msg if {
	some c in containers
	not c.securityContext.runAsNonRoot == true
	not pod_spec.securityContext.runAsNonRoot == true
	msg := sprintf("%s/%s: container '%s' must run as non-root", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	c.securityContext.privileged == true
	msg := sprintf("%s/%s: container '%s' must not be privileged", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	not c.securityContext.allowPrivilegeEscalation == false
	msg := sprintf("%s/%s: container '%s' must set allowPrivilegeEscalation=false", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	not c.securityContext.readOnlyRootFilesystem == true
	msg := sprintf("%s/%s: container '%s' must use a read-only root filesystem", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	not "ALL" in c.securityContext.capabilities.drop
	msg := sprintf("%s/%s: container '%s' must drop ALL capabilities", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	not c.resources.limits.memory
	msg := sprintf("%s/%s: container '%s' must define memory limits", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	endswith(c.image, ":latest")
	msg := sprintf("%s/%s: container '%s' must not use the ':latest' tag", [input.kind, input.metadata.name, c.name])
}

deny contains msg if {
	some c in containers
	not startswith(c.image, "ghcr.io/ds411225/")
	msg := sprintf("%s/%s: image '%s' is not from the trusted registry", [input.kind, input.metadata.name, c.image])
}

deny contains msg if {
	workload_kinds[input.kind]
	not pod_spec.securityContext.seccompProfile.type
	msg := sprintf("%s/%s: pod must set a seccompProfile", [input.kind, input.metadata.name])
}

warn contains msg if {
	some c in containers
	not c.livenessProbe
	msg := sprintf("%s/%s: container '%s' has no livenessProbe", [input.kind, input.metadata.name, c.name])
}

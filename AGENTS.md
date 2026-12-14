# Instructions for coding agents

Read [the versioned architecture](docs/architecture.md) before editing code. Keep a single project under client. Calls descend from the closest common coordinator. Children expose data only. No parent references, reverse signals, callbacks, global routing or sibling service injection. The root test runner follows the same rule. Keep gameplay content outside the install and tests out of exports.

Present any proposed change of module boundary or dependency direction to the owner for a decision before implementing it. Never relax the spec to accommodate existing code. Run the local verification in README and complete the architecture section of the PR template. Use the pinned Unity client as the behavior reference. Record manual review gaps and the digest of the same installed APK across content and input tests. Never substitute generated artwork or stage a second project.

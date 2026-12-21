// PKGPATH: gno.land/r/test/provider
package provider

import (
	"gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
)

var duplicate bool

var conflict string

var resolvedVersion string

var resolvedOutcome string

var resolvedMode string

var missingCode string

var unknownCode string

var deprecatedFallback string

var unsealedAllowed bool

var unsealedCode string

func init(cur realm) {
	manifest := xrealm.Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: xrealm.Version{Major: 1, Minor: 0, Patch: 0},
		Provides: []xrealm.Capability{
			{Name: "demo.ping", Mode: xrealm.ModeWrite},
		},
	}.Seal()
	println(registry.Register(cross(cur), manifest).IsOK())
	duplicate = registry.Register(cross(cur), manifest).IsOK()
	forged := manifest
	forged.Provides = []xrealm.Capability{{Name: "demo.pong", Mode: xrealm.ModeRead}}
	conflict = registry.Register(cross(cur), forged).Failure.Code.String()
	resolved, capability, outcome := registry.Resolve(cross(cur), "gno.land/r/test/provider", "demo.ping")
	resolvedOutcome = outcome.Status.String()
	resolvedVersion = resolved.Version.String()
	resolvedMode = capability.Mode.String()
	_, _, missing := registry.Resolve(cross(cur), "gno.land/r/test/provider", "demo.absent")
	missingCode = missing.Failure.Code.String()
	_, _, unknown := registry.Resolve(cross(cur), "gno.land/r/test/nowhere", "demo.ping")
	unknownCode = unknown.Failure.Code.String()
	newer := xrealm.Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: xrealm.Version{Major: 1, Minor: 2, Patch: 0},
		Provides: []xrealm.Capability{
			{Name: "demo.ping", Mode: xrealm.ModeWrite},
		},
	}.Seal()
	registry.Register(cross(cur), newer)
	registry.Deprecate(cross(cur), "gno.land/r/test/provider", newer.Version, "test deprecation")
	fallback, _, fallbackOutcome := registry.Resolve(cross(cur), "gno.land/r/test/provider", "demo.ping")
	if fallbackOutcome.IsOK() {
		deprecatedFallback = fallback.Version.String()
	} else {
		deprecatedFallback = fallbackOutcome.Failure.Code.String()
	}
	unsealed := manifest
	unsealed.Hash = ""
	unsealedOutcome := registry.Register(cross(cur), unsealed)
	unsealedAllowed = unsealedOutcome.IsOK()
	if unsealedOutcome.Failure != nil {
		unsealedCode = unsealedOutcome.Failure.Code.String()
	}
}

func main() {
	println(duplicate)
	println(conflict)
	println(resolvedOutcome)
	println(resolvedVersion)
	println(resolvedMode)
	println(missingCode)
	println(unknownCode)
	println(deprecatedFallback)
	println(unsealedAllowed)
	println(unsealedCode)
}

// Output:
// true
// true
// manifest-unsealed
// passed
// 1.0.0
// write
// capability-missing
// not-registered
// 1.0.0
// false
// manifest-unsealed

// PKGPATH: gno.land/r/test/registry
package registry

import (
	"gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
)

var (
	beforeVersion     string
	deprecatedOutcome string
	deprecatedCode    string
	fallbackVersion   string
	fallbackOK        bool
)

func init(cur realm) {
	old := xrealm.Manifest{
		Realm:    "gno.land/r/test/registry",
		Version:  xrealm.Version{Major: 1, Minor: 0, Patch: 0},
		Provides: []xrealm.Capability{{Name: "demo.ping", Mode: xrealm.ModeWrite}},
	}.Seal()
	newer := xrealm.Manifest{
		Realm:    "gno.land/r/test/registry",
		Version:  xrealm.Version{Major: 1, Minor: 1, Patch: 0},
		Provides: []xrealm.Capability{{Name: "demo.ping", Mode: xrealm.ModeWrite}},
	}.Seal()
	registry.Register(cross(cur), old)
	registry.Register(cross(cur), newer)
	before, _, beforeOutcome := registry.Resolve(cross(cur), "gno.land/r/test/registry", "demo.ping")
	if beforeOutcome.IsOK() {
		beforeVersion = before.Version.String()
	}
	first := registry.Deprecate(cross(cur), "gno.land/r/test/registry", newer.Version, "superseded")
	deprecatedOutcome = first.Status.String()
	if first.Failure != nil {
		deprecatedCode = first.Failure.Code.String()
	}
	fallback, _, fallbackOutcome := registry.Resolve(cross(cur), "gno.land/r/test/registry", "demo.ping")
	fallbackOK = fallbackOutcome.IsOK()
	if fallbackOK {
		fallbackVersion = fallback.Version.String()
	}
}

func main() {
	println(beforeVersion)
	println(deprecatedOutcome)
	println(deprecatedCode)
	println(fallbackVersion)
	println(fallbackOK)
}

// Output:
// 1.1.0
// passed
// 
// 1.0.0
// true

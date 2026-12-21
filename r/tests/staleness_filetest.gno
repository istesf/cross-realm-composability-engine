// PKGPATH: gno.land/r/test/staleness
package staleness

import (
	"gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
)

var provider xrealm.Manifest

var staleCode string

var clonedIsolated bool

var cloneSealed bool

func init(cur realm) {
	provider = xrealm.Manifest{
		Realm:    "gno.land/r/test/staleness",
		Version:  xrealm.Version{Major: 1, Minor: 0, Patch: 0},
		Provides: []xrealm.Capability{{Name: "demo.ping", Mode: xrealm.ModeWrite}},
	}.Seal()
	registry.Register(cross(cur), provider)
	resolved, _, outcome := registry.Resolve(cross(cur), "gno.land/r/test/staleness", "demo.ping")
	if !outcome.IsOK() {
		panic("resolve failed")
	}
	registry.Deprecate(cross(cur), "gno.land/r/test/staleness", resolved.Version, "deprecated between resolve and append")
	receipt := xrealm.Receipt{
		Composer: "gno.land/r/test/staleness",
		Origin:   "user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w",
		Steps: []xrealm.Step{{
			Provider:   resolved.Realm,
			Capability: "demo.ping",
			Version:    resolved.Version,
			Status:     xrealm.StatusPassed,
			Before:     xrealm.SnapshotHash(xrealm.Snapshot{Version: resolved.Version, Metrics: []xrealm.Metric{{Key: "k", Value: 0}}}),
			After:      xrealm.SnapshotHash(xrealm.Snapshot{Version: resolved.Version, Metrics: []xrealm.Metric{{Key: "k", Value: 1}}}),
			Expected:   []xrealm.Delta{{Key: "k", Value: 1}},
			Verified:   true,
		}},
		Result: xrealm.Passed(),
	}.Seal()
	appended := registry.AppendReceipt(cross(cur), receipt)
	if appended.IsOK() {
		staleCode = "accepted"
	} else {
		staleCode = appended.Failure.Code.String()
	}
	clone := provider.Clone()
	clone.Version = xrealm.Version{Major: 9, Minor: 9, Patch: 9}
	clone.Provides[0].Name = "mutated"
	clonedIsolated = provider.Provides[0].Name == "demo.ping" && provider.Version.String() == "1.0.0"
	cloneSealed = provider.IsSealed()
}

func main() {
	println(staleCode)
	println(clonedIsolated)
	println(cloneSealed)
}

// Output:
// deprecated
// true
// true

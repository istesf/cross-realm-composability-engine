// PKGPATH: gno.land/r/test/authz
package authz

import (
	"gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
)

var foreignComposerAllowed bool

var foreignComposerCode string

var unsealedAllowed bool

var unsealedCode string

var replayFirst bool

var replaySecond bool

var countsAfterFirst int

var countsAfterSecond int

func init(cur realm) {
	provider := xrealm.Manifest{
		Realm:    "gno.land/r/test/authz",
		Version:  xrealm.Version{Major: 1, Minor: 0, Patch: 0},
		Provides: []xrealm.Capability{{Name: "cap", Mode: xrealm.ModeWrite}},
	}.Seal()
	registry.Register(cross(cur), provider)
	foreign := xrealm.Receipt{
		Composer: "gno.land/r/test/victim",
		Origin:   "user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w",
		Steps: []xrealm.Step{{
			Provider:   "gno.land/r/test/victim",
			Capability: "victim.cap",
			Version:    xrealm.Version{Major: 1, Minor: 0, Patch: 0},
			Status:     xrealm.StatusPassed,
			Before:     xrealm.SnapshotHash(xrealm.Snapshot{Version: xrealm.Version{1, 0, 0}, Metrics: []xrealm.Metric{{Key: "k", Value: 0}}}),
			After:      xrealm.SnapshotHash(xrealm.Snapshot{Version: xrealm.Version{1, 0, 0}, Metrics: []xrealm.Metric{{Key: "k", Value: 1}}}),
			Expected:   []xrealm.Delta{{Key: "k", Value: 1}},
			Verified:   true,
		}},
		Result: xrealm.Passed(),
	}.Seal()
	foreignOutcome := registry.AppendReceipt(cross(cur), foreign)
	foreignComposerAllowed = foreignOutcome.IsOK()
	if foreignOutcome.Failure != nil {
		foreignComposerCode = foreignOutcome.Failure.Code.String()
	}
	own := xrealm.Receipt{
		Composer: "gno.land/r/test/authz",
		Origin:   "user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w",
		Steps: []xrealm.Step{{
			Provider:   "gno.land/r/test/authz",
			Capability: "cap",
			Version:    xrealm.Version{Major: 1, Minor: 0, Patch: 0},
			Status:     xrealm.StatusPassed,
			Before:     xrealm.SnapshotHash(xrealm.Snapshot{Version: xrealm.Version{1, 0, 0}, Metrics: []xrealm.Metric{{Key: "k", Value: 0}}}),
			After:      xrealm.SnapshotHash(xrealm.Snapshot{Version: xrealm.Version{1, 0, 0}, Metrics: []xrealm.Metric{{Key: "k", Value: 1}}}),
			Expected:   []xrealm.Delta{{Key: "k", Value: 1}},
			Verified:   true,
		}},
		Result: xrealm.Passed(),
	}
	unsealedOutcome := registry.AppendReceipt(cross(cur), own)
	unsealedAllowed = unsealedOutcome.IsOK()
	if unsealedOutcome.Failure != nil {
		unsealedCode = unsealedOutcome.Failure.Code.String()
	}
	sealed := own.Seal()
	replayFirst = registry.AppendReceipt(cross(cur), sealed).IsOK()
	_, countsAfterFirst = registry.Counts()
	replaySecond = registry.AppendReceipt(cross(cur), sealed).IsOK()
	_, countsAfterSecond = registry.Counts()
}

func main() {
	println(foreignComposerAllowed)
	println(foreignComposerCode)
	println(unsealedAllowed)
	println(unsealedCode)
	println(replayFirst)
	println(replaySecond)
	println(countsAfterFirst)
	println(countsAfterSecond)
}

// Output:
// false
// origin-not-allowed
// false
// receipt-invalid
// true
// true
// 1
// 1

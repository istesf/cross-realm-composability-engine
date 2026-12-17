// PKGPATH: gno.land/r/test/attacker
package attacker_test

import (
	"gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v2"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2"
)

var allowed bool

var code string

var detail string

func init(cur realm) {
	forged := xrealm.Manifest{
		Realm:   "gno.land/r/test/victim",
		Version: xrealm.Version{Major: 1, Minor: 0, Patch: 0},
		Provides: []xrealm.Capability{
			{Name: "victim.withdraw", Mode: xrealm.ModeWrite},
		},
	}.Seal()
	outcome := registry.Register(cross(cur), forged)
	allowed = outcome.IsOK()
	code = outcome.Failure.Code.String()
	detail = outcome.Failure.Detail
}

func main() {
	println(allowed)
	println(code)
	println(detail)
}

// Output:
// false
// origin-not-allowed
// gno.land/r/test/attacker

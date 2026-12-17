// PKGPATH: gno.land/r/test/rollback
package rollback_test

import (
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v2"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/liar/v2"
)

var trapped bool

var balanceAfter int64

func init(cur realm) {
	liar.Publish(cross(cur))
	exception := revive(func() {
		demo.ComposeWithLiar(cross(cur), 10)
	})
	trapped = exception != nil
	balanceAfter = liar.Snapshot(cross(cur)).Metrics[0].Value
}

func main() {
	println(trapped)
	println(balanceAfter)
}

// Output:
// true
// 0

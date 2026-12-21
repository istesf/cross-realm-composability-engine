// PKGPATH: gno.land/r/test/rollback
package rollback

import (
	"gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/liar/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
)

var trapped bool

var failureCode string

var failureSubject string

var balanceKeyFound bool

var balanceAfter int64

var diagnosticAfter int64

var manifestCountBefore int

var receiptCountBefore int

var manifestCountAfter int

var receiptCountAfter int

var lastReceiptBefore string

var lastReceiptAfter string

func init(cur realm) {
	liar.Publish(cross(cur))
	manifestCountBefore, receiptCountBefore = registry.Counts()
	lastReceiptBefore = string(demo.LastReceipt())
	callback := func() {
		demo.ComposeWithLiar(cross(cur), 10)
	}
	exception := revive(callback)
	trapped = exception != nil
	inspectFailure(exception)
	snapshot := liar.Snapshot(cross(cur))
	value, found := snapshot.Value("liar.deposited")
	balanceKeyFound = found
	balanceAfter = value
	diagnosticAfter = liar.Reveal(cross(cur))
	manifestCountAfter, receiptCountAfter = registry.Counts()
	lastReceiptAfter = string(demo.LastReceipt())
}

func inspectFailure(exception any) {
	failure, ok := exception.(*xrealm.Failure)
	if !ok {
		return
	}
	failureCode = failure.Code.String()
	failureSubject = failure.Subject
}

func main() {
	println(trapped)
	println(failureCode)
	println(failureSubject)
	println(balanceKeyFound)
	println(balanceAfter)
	println(diagnosticAfter)
	println(manifestCountBefore)
	println(receiptCountBefore)
	println(manifestCountAfter)
	println(receiptCountAfter)
	println(lastReceiptBefore == "")
	println(lastReceiptAfter == "")
}

// Output:
// true
// postcondition-failed
// delta
// true
// 0
// 10
// 1
// 0
// 1
// 0
// true
// true

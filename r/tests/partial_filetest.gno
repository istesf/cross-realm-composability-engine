// PKGPATH: gno.land/r/test/partial
package partial

import (
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echov2/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/vault/v3"
)

var echoBefore int64

var echoAfter int64

var vaultBefore int64

var vaultAfter int64

var manifestsBefore int

var receiptsBefore int

var manifestsAfter int

var receiptsAfter int

var code string

func init(cur realm) {
	echov2.Publish(cross(cur))
	vault.Publish(cross(cur))
	echoBefore = echov2.Count(cross(cur))
	vaultBefore = vault.Balance(cross(cur))
	manifestsBefore, receiptsBefore = registry.Counts()
	_, outcome := demo.ComposeIncompatible(cross(cur), 1)
	code = outcome.Failure.Code.String()
	echoAfter = echov2.Count(cross(cur))
	vaultAfter = vault.Balance(cross(cur))
	manifestsAfter, receiptsAfter = registry.Counts()
}

func main() {
	println(code)
	println(echoBefore)
	println(echoAfter)
	println(vaultBefore)
	println(vaultAfter)
	println(manifestsBefore)
	println(manifestsAfter)
	println(receiptsBefore)
	println(receiptsAfter)
}

// Output:
// version-incompatible
// 0
// 0
// 0
// 0
// 2
// 2
// 0
// 1

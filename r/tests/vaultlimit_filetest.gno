// PKGPATH: gno.land/r/test/vaultlimit
package vaultlimit

import (
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/vault/v3"
)

var zeroCode string

var aboveSingleLimitCode string

var accepted int64

var rejectedCode string

var balance int64

var snapshotValue int64

func init(cur realm) {
	zero := vault.Deposit(cross(cur), 0)
	if !zero.IsOK() {
		zeroCode = zero.Failure.Code.String()
	}
	above := vault.Deposit(cross(cur), 1000001)
	if !above.IsOK() {
		aboveSingleLimitCode = above.Failure.Code.String()
	}
	var i int64 = 0
	for i < 9008 {
		if vault.Deposit(cross(cur), 1000000).IsOK() {
			accepted = accepted + 1
		}
		i = i + 1
	}
	outcome := vault.Deposit(cross(cur), 1)
	if !outcome.IsOK() {
		rejectedCode = outcome.Failure.Code.String()
	}
	balance = vault.Balance(cross(cur))
	snapshotValue = vault.Snapshot(cross(cur)).Metrics[0].Value
}

func main() {
	println(zeroCode)
	println(aboveSingleLimitCode)
	println(accepted)
	println(rejectedCode)
	println(balance)
	println(snapshotValue)
}

// Output:
// precondition-failed
// precondition-failed
// 9008
// 
// 9008000001
// 9008000001

// PKGPATH: gno.land/r/test/driver
package driver_test

import (
	"strings"

	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v2"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echov2/v2"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/vault/v2"
)

var firstStatus string

var firstSteps int

var secondStatus string

var echoCount int64

var vaultBalance int64

var incompatibleCode string

var missingCode string

var manifestCount int

var receiptCount int

var lastMatches bool

var receiptVisible bool

var hashesDiffer bool

func init(cur realm) {
	echov2.Publish(cross(cur))
	vault.Publish(cross(cur))
	first, firstOutcome := demo.Compose(cross(cur), 500)
	firstStatus = firstOutcome.Status.String()
	firstSteps = len(first.Steps)
	hashesDiffer = first.Steps[0].Before != first.Steps[0].After
	second, _ := demo.Compose(cross(cur), 200)
	secondStatus = second.Result.Status.String()
	echoCount = echov2.Snapshot(cross(cur)).Metrics[0].Value
	vaultBalance = vault.Snapshot(cross(cur)).Metrics[0].Value
	_, incompatibleOutcome := demo.ComposeIncompatible(cross(cur), 1)
	incompatibleCode = incompatibleOutcome.Failure.Code.String()
	_, missingOutcome := demo.ComposeMissingCapability(cross(cur), 1)
	missingCode = missingOutcome.Failure.Code.String()
	manifestCount, receiptCount = registry.Counts()
	lastMatches = demo.LastReceipt() == second.ID
	receiptVisible = strings.Contains(registry.Render(string(second.ID)[:8]), "passed")
}

func main() {
	println(firstStatus)
	println(firstSteps)
	println(secondStatus)
	println(echoCount)
	println(vaultBalance)
	println(incompatibleCode)
	println(missingCode)
	println(manifestCount)
	println(receiptCount)
	println(lastMatches)
	println(receiptVisible)
	println(hashesDiffer)
}

// Output:
// passed
// 2
// passed
// 2
// 700
// version-incompatible
// capability-missing
// 2
// 4
// true
// true
// true

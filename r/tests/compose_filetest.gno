// PKGPATH: gno.land/r/test/driver
package driver

import (
	"strings"

	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echov2/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3"
	"gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/vault/v3"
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

var lastRenderedHasID bool

var renderUnknownPath bool

var shortPrefixRejected bool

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
	receiptVisible = strings.Contains(registry.Render(string(second.ID)[:16]), "passed")
	shortPrefixRejected = strings.Contains(registry.Render(string(second.ID)[:8]), "at least 16")
	lastRenderedHasID = strings.Contains(demo.Render(""), string(second.ID))
	renderUnknownPath = strings.Contains(demo.Render("extra"), "Unknown path")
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
	println(lastRenderedHasID)
	println(renderUnknownPath)
	println(shortPrefixRejected)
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
// true
// true
// true

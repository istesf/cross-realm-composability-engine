package xrealm

import (
	"strings"
	"testing"
)

const testOrigin = "user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w"

func TestReceiptSealIsStable(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w",
		Steps: []Step{
			{
				Provider:   "gno.land/r/test/provider",
				Capability: "cap",
				Version:    Version{1, 0, 0},
				Status:     StatusPassed,
				Before:     hashText("before"),
				After:      hashText("after"),
				Expected:   []Delta{{Key: "count", Value: 1}},
				Verified:   true,
			},
		},
		Result: Passed(),
	}.Seal()
	if !receipt.IsSealed() {
		t.Fatal("sealed receipt reports unsealed")
	}
	tampered := receipt
	tampered.Origin = "user:g1other"
	if tampered.IsSealed() {
		t.Fatal("tampered receipt stays sealed")
	}
}

func TestReceiptRejectsInvalidOrigin(t *testing.T) {
	cases := []string{"", "g1origin", strings.Repeat("a", maxOriginLength+1)}
	for _, origin := range cases {
		receipt := Receipt{
			Composer: "gno.land/r/test/composer",
			Origin:   origin,
			Steps: []Step{
				{
					Provider:   "gno.land/r/test/provider",
					Capability: "cap",
					Version:    Version{1, 0, 0},
					Status:     StatusPassed,
					Before:     hashText("before"),
					After:      hashText("after"),
				},
			},
			Result: Passed(),
		}
		if outcome := receipt.Validate(); outcome.IsOK() {
			t.Fatalf("invalid origin accepted: %q", origin)
		}
	}
	validKinds := []string{
		"user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w",
		"realm:gno.land/r/test/caller",
		"gno.land/r/test/caller",
		"g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w",
	}
	for _, origin := range validKinds {
		receipt := validReceipt()
		receipt.Origin = origin
		if outcome := receipt.Validate(); !outcome.IsOK() {
			t.Fatalf("valid origin rejected: %q", origin)
		}
	}
	if (Receipt{Origin: "bot:g1abc"}).Validate().IsOK() {
		t.Fatal("unknown origin kind accepted")
	}
}

func TestReceiptRejectsFailedStepWithoutCode(t *testing.T) {
	receipt := validReceipt()
	receipt.Steps[0].Status = StatusFailed
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("failed step without code accepted")
	}
}

func TestReceiptRejectsEmptySteps(t *testing.T) {
	receipt := Receipt{Composer: "gno.land/r/test/composer", Origin: testOrigin}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("receipt without steps accepted")
	}
}

func TestReceiptRejectsZeroResult(t *testing.T) {
	receipt := validReceipt()
	receipt.Result = Outcome{}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("zero result status accepted")
	}
}

func validReceipt() Receipt {
	return Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   testOrigin,
		Steps: []Step{
			{
				Provider:   "gno.land/r/test/provider",
				Capability: "cap",
				Version:    Version{1, 0, 0},
				Status:     StatusPassed,
				Before:     hashText("before"),
				After:      hashText("after"),
				Expected:   []Delta{{Key: "count", Value: 1}},
				Verified:   true,
			},
		},
		Result: Passed(),
	}
}

func TestReceiptRejectsShortAttestation(t *testing.T) {
	receipt := validReceipt()
	receipt.Steps[0].Before = "ab12"
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("short attestation hash accepted")
	}
}

func TestReceiptRejectsOutOfRangeFailureCode(t *testing.T) {
	receipt := validReceipt()
	receipt.Result = Failed(FailureCode(999), "subject", "detail")
	receipt.Steps[0].Status = StatusFailed
	receipt.Steps[0].Failure = FailureCode(999)
	receipt.Steps[0].Before = ""
	receipt.Steps[0].After = ""
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("out of range failure code accepted")
	}
}

func TestReceiptRejectsOversizedFailureDetail(t *testing.T) {
	receipt := validReceipt()
	receipt.Result = Failed(ErrPostconditionFailed, "subject", oversizedDetail())
	receipt.Steps[0].Status = StatusFailed
	receipt.Steps[0].Failure = ErrPostconditionFailed
	receipt.Steps[0].Before = ""
	receipt.Steps[0].After = ""
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("oversized failure detail accepted")
	}
}

func oversizedDetail() string {
	detail := ""
	for index := 0; index <= maxFailureDetailLength; index++ {
		detail = detail + "d"
	}
	return detail
}

func TestReceiptStepLimit(t *testing.T) {
	receipt := validReceipt()
	receipt.Steps = manySteps(maxReceiptSteps)
	if outcome := receipt.Validate(); !outcome.IsOK() {
		t.Fatal("receipt at the step limit rejected")
	}
	receipt.Steps = manySteps(maxReceiptSteps + 1)
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("receipt above the step limit accepted")
	}
}

func manySteps(count int) []Step {
	steps := []Step{}
	for index := 0; index < count; index++ {
		steps = append(steps, Step{
			Provider:   "gno.land/r/test/provider",
			Capability: "cap",
			Version:    Version{1, 0, 0},
			Status:     StatusPassed,
			Before:     hashText("before"),
			After:      hashText("after"),
			Expected:   []Delta{{Key: "count", Value: 1}},
			Verified:   true,
		})
	}
	return steps
}

func TestReceiptRejectsFailedNoneResult(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   testOrigin,
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "cap", Version: Version{1, 0, 0}, Status: StatusFailed, Failure: ErrPreconditionFailed},
		},
		Result: Failed(ErrNone, "subject", "detail"),
	}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("failed result with ErrNone accepted")
	}
}

func TestReceiptRejectsUnverifiedPassedStep(t *testing.T) {
	receipt := validReceipt()
	receipt.Steps[0].Verified = false
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("passed step without verified postcondition accepted")
	}
	receipt = validReceipt()
	receipt.Steps[0].Expected = nil
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("passed step without expected deltas accepted")
	}
}

func TestReceiptRejectsPassedStepWithoutStateChange(t *testing.T) {
	receipt := validReceipt()
	receipt.Steps[0].After = receipt.Steps[0].Before
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("passed step with identical attestation hashes accepted")
	}
}

func TestReceiptRejectsOriginWithMarkdownChars(t *testing.T) {
	cases := []string{"user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w|", "user:g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w`"}
	for _, origin := range cases {
		receipt := validReceipt()
		receipt.Origin = origin
		if outcome := receipt.Validate(); outcome.IsOK() {
			t.Fatalf("origin with disallowed characters accepted: %q", origin)
		}
	}
}

func TestReceiptRejectsFailedResultWithoutSteps(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   testOrigin,
		Result:   Failed(ErrPostconditionFailed, "subject", "detail"),
	}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("failed receipt without a step accepted")
	}
	if outcome := receipt.Validate(); outcome.Failure.Code != ErrReceiptInvalid {
		t.Fatalf("wrong failure code: %s", outcome.Failure.Code.String())
	}
}

func TestReceiptTamperMatrixBreaksSeal(t *testing.T) {
	base := validReceipt().Seal()
	if !base.IsSealed() {
		t.Fatal("sealed receipt reports unsealed")
	}
	cases := []struct {
		name  string
		apply func(Receipt) Receipt
	}{
		{"composer", func(r Receipt) Receipt { r.Composer = "gno.land/r/test/other"; return r }},
		{"origin", func(r Receipt) Receipt { r.Origin = "user:g1other"; return r }},
		{"result status", func(r Receipt) Receipt { r.Result = Failed(ErrPostconditionFailed, "s", "d"); return r }},
		{"failure code", func(r Receipt) Receipt {
			r.Result = Failed(ErrCapabilityMissing, "s", "d")
			return r
		}},
		{"failure subject", func(r Receipt) Receipt {
			r.Result = Failed(ErrPostconditionFailed, "s", "d")
			r.Result.Failure.Subject = "other"
			return r
		}},
		{"failure detail", func(r Receipt) Receipt {
			r.Result = Failed(ErrPostconditionFailed, "s", "d")
			r.Result.Failure.Detail = "other"
			return r
		}},
		{"step provider", func(r Receipt) Receipt { r.Steps[0].Provider = "gno.land/r/test/other"; return r }},
		{"step capability", func(r Receipt) Receipt { r.Steps[0].Capability = "other"; return r }},
		{"step version", func(r Receipt) Receipt { r.Steps[0].Version = Version{1, 0, 1}; return r }},
		{"step status", func(r Receipt) Receipt {
			r.Steps[0].Status = StatusFailed
			r.Steps[0].Failure = ErrPostconditionFailed
			r.Steps[0].Before = ""
			r.Steps[0].After = ""
			r.Steps[0].Expected = nil
			r.Steps[0].Verified = false
			r.Result = Failed(ErrPostconditionFailed, "s", "d")
			return r
		}},
		{"step failure", func(r Receipt) Receipt { r.Steps[0].Failure = ErrCapabilityMissing; return r }},
		{"step before", func(r Receipt) Receipt { r.Steps[0].Before = hashText("other"); return r }},
		{"step after", func(r Receipt) Receipt { r.Steps[0].After = hashText("other"); return r }},
		{"step expected", func(r Receipt) Receipt { r.Steps[0].Expected = []Delta{{Key: "count", Value: 2}}; return r }},
		{"step verified", func(r Receipt) Receipt { r.Steps[0].Verified = false; return r }},
	}
	for _, testCase := range cases {
		tampered := testCase.apply(validReceipt().Seal())
		if tampered.IsSealed() {
			t.Fatalf("%s tamper keeps the seal", testCase.name)
		}
	}
}

func TestReceiptGoldenID(t *testing.T) {
	sealed := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   testOrigin,
		Steps: []Step{
			{
				Provider:   "gno.land/r/test/provider",
				Capability: "cap",
				Version:    Version{1, 0, 0},
				Status:     StatusPassed,
				Before:     hashText("before"),
				After:      hashText("after"),
				Expected:   []Delta{{Key: "count", Value: 1}},
				Verified:   true,
			},
		},
		Result: Passed(),
	}.Seal()
	if sealed.ID != CompositionID(goldenReceiptID) {
		t.Fatalf("receipt canon drifted: %s", sealed.ID)
	}
}

const goldenReceiptID = "27791669f0034492a175a2e0e86104e084fdfca3d35dc19a34c0ef5a21bb163a"

func TestReceiptResealIsIdempotent(t *testing.T) {
	sealed := validReceipt().Seal()
	if sealed.Seal().ID != sealed.ID {
		t.Fatal("resealing changes the identity")
	}
}

func TestReceiptIsSealedBoundaries(t *testing.T) {
	unsealed := validReceipt()
	if unsealed.IsSealed() {
		t.Fatal("unsealed receipt reports sealed")
	}
	forged := validReceipt().Seal()
	forged.ID = CompositionID(hashText("forged"))
	if forged.IsSealed() {
		t.Fatal("forged ID passes the seal check")
	}
}

func TestReceiptCloneIsIsolated(t *testing.T) {
	failing := validReceipt()
	failing.Result = Failed(ErrPostconditionFailed, "s", "d")
	failing.Steps[0].Status = StatusFailed
	failing.Steps[0].Failure = ErrPostconditionFailed
	failing.Steps[0].Before = ""
	failing.Steps[0].After = ""
	failing.Steps[0].Expected = nil
	failing.Steps[0].Verified = false
	sealed := failing.Seal()
	clone := sealed.Clone()
	clone.Steps[0].Capability = "other"
	clone.Result.Failure.Subject = "other"
	if sealed.Steps[0].Capability != "cap" {
		t.Fatal("clone mutates the original steps")
	}
	if sealed.Result.Failure.Subject == "other" {
		t.Fatal("clone mutates the original failure")
	}
	if !sealed.IsSealed() {
		t.Fatal("clone mutation breaks the original seal")
	}
}

func TestReceiptRejectsPassedResultWithFailedSteps(t *testing.T) {
	receipt := validReceipt()
	receipt.Steps[0].Status = StatusFailed
	receipt.Steps[0].Failure = ErrPostconditionFailed
	receipt.Steps[0].Before = ""
	receipt.Steps[0].After = ""
	receipt.Steps[0].Expected = nil
	receipt.Steps[0].Verified = false
	receipt.Result = Passed()
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("passed result with only failed steps accepted")
	}
	if outcome := receipt.Validate(); outcome.Failure.Code != ErrReceiptInvalid {
		t.Fatalf("wrong failure code: %s", outcome.Failure.Code.String())
	}
}

func TestReceiptSealCoversExpectedDeltas(t *testing.T) {
	receipt := validReceipt().Seal()
	tampered := receipt.Clone()
	tampered.Steps[0].Expected[0].Value = 2
	if tampered.IsSealed() {
		t.Fatal("changing Expected kept the receipt sealed")
	}
	tampered = receipt.Clone()
	tampered.Steps[0].Verified = false
	if tampered.IsSealed() {
		t.Fatal("changing Verified kept the receipt sealed")
	}
}

func TestReceiptSealCoversFailureNarrative(t *testing.T) {
	sealed := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   testOrigin,
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "cap", Version: Version{1, 0, 0}, Status: StatusFailed, Failure: ErrPostconditionFailed},
		},
		Result: Failed(ErrPostconditionFailed, "subject", "detail"),
	}.Seal()
	if !sealed.IsSealed() {
		t.Fatal("failed receipt reports unsealed")
	}
	tampered := sealed.Clone()
	tampered.Result.Failure.Subject = "other"
	if tampered.IsSealed() {
		t.Fatal("changing Failure.Subject kept the receipt sealed")
	}
}

package xrealm

import "testing"

func TestReceiptSealIsStable(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "board.post", Version: Version{1, 0, 0}, Status: StatusPassed, Before: "hash-a", After: "hash-b"},
		},
		Result: Passed(),
	}.Seal()
	if !receipt.IsSealed() {
		t.Fatal("sealed receipt reports unsealed")
	}
	tampered := receipt
	tampered.Origin = "g1other"
	if tampered.IsSealed() {
		t.Fatal("tampered receipt stays sealed")
	}
}

func TestReceiptRejectsFailedStepWithoutCode(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "board.post", Status: StatusFailed},
		},
		Result: Passed(),
	}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("failed step without code accepted")
	}
}

func TestReceiptRejectsEmptySteps(t *testing.T) {
	receipt := Receipt{Composer: "gno.land/r/test/composer", Origin: "g1origin"}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("receipt without steps accepted")
	}
}

func TestReceiptRejectsZeroResult(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "cap", Version: Version{1, 0, 0}, Status: StatusPassed, Before: "a", After: "b"},
		},
	}
	if outcome := receipt.Validate(); outcome.IsOK() {
		t.Fatal("zero result status accepted")
	}
}

func TestReceiptCanonicalIsInjective(t *testing.T) {
	first := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "cap", Version: Version{1, 0, 0}, Status: StatusPassed, Before: "ab12", After: "cd34:ef56"},
		},
		Result: Passed(),
	}.Seal()
	second := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "cap", Version: Version{1, 0, 0}, Status: StatusPassed, Before: "ab12:cd34", After: "ef56"},
		},
		Result: Passed(),
	}.Seal()
	if first.ID == second.ID {
		t.Fatal("canonical collision: separator in fields produced the same receipt ID")
	}
}

func TestReceiptSealCoversFailureNarrative(t *testing.T) {
	sealed := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "cap", Version: Version{1, 0, 0}, Status: StatusFailed, Failure: ErrPostconditionFailed},
		},
		Result: Failed(ErrPostconditionFailed, "subject", "detail"),
	}.Seal()
	tampered := sealed.Clone()
	tampered.Result.Failure.Subject = "other"
	if tampered.IsSealed() {
		t.Fatal("changing Failure.Subject kept the receipt sealed")
	}
	tampered = sealed.Clone()
	tampered.Result.Failure.Detail = "other"
	if tampered.IsSealed() {
		t.Fatal("changing Failure.Detail kept the receipt sealed")
	}
}

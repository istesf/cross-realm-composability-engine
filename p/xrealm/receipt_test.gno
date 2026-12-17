package xrealm

import "testing"

func TestReceiptSealIsStable(t *testing.T) {
	receipt := Receipt{
		Composer: "gno.land/r/test/composer",
		Origin:   "g1origin",
		Steps: []Step{
			{Provider: "gno.land/r/test/provider", Capability: "board.post", Version: Version{1, 0, 0}, Status: StatusPassed},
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

package xrealm

import "testing"

func TestFailureCodeNamesAreStable(t *testing.T) {
	names := []string{
		"none",
		"manifest-invalid",
		"not-registered",
		"capability-missing",
		"version-incompatible",
		"mode-unsupported",
		"realm-mismatch",
		"origin-not-allowed",
		"stale-token",
		"precondition-failed",
		"postcondition-failed",
		"duplicate-version",
		"deprecated",
		"receipt-invalid",
		"receipt-unauthorized",
		"snapshot-invalid",
		"registry-full",
		"manifest-unsealed",
	}
	for code, want := range names {
		if got := FailureCode(code).String(); got != want {
			t.Fatalf("failure code %d: got %q want %q", code, got, want)
		}
	}
	seen := []string{}
	for code := range names {
		value := FailureCode(code).String()
		for _, known := range seen {
			if known == value {
				t.Fatalf("duplicate failure code name %q", value)
			}
		}
		seen = append(seen, value)
	}
}

func TestFailureCodeValidRange(t *testing.T) {
	if ErrNone != 0 {
		t.Fatal("ErrNone is not zero")
	}
	if ErrManifestInvalid != 1 {
		t.Fatal("ErrManifestInvalid is not 1")
	}
	if ErrOriginNotAllowed != 7 {
		t.Fatal("ErrOriginNotAllowed is not 7")
	}
	if ErrRegistryFull != 16 {
		t.Fatal("ErrRegistryFull is not 16")
	}
	if ErrManifestUnsealed != 17 {
		t.Fatal("ErrManifestUnsealed is not 17")
	}
	if !ErrNone.Valid() {
		t.Fatal("ErrNone reported invalid")
	}
	if !ErrSnapshotInvalid.Valid() {
		t.Fatal("ErrSnapshotInvalid reported invalid")
	}
	if !ErrRegistryFull.Valid() {
		t.Fatal("ErrRegistryFull reported invalid")
	}
	if FailureCode(-1).Valid() {
		t.Fatal("negative failure code reported valid")
	}
	if FailureCode(999).Valid() {
		t.Fatal("out of range failure code reported valid")
	}
}

func TestOutcomeIsValid(t *testing.T) {
	if !Passed().IsValid() {
		t.Fatal("passed outcome reported invalid")
	}
	if !Failed(ErrPreconditionFailed, "subject", "detail").IsValid() {
		t.Fatal("failed outcome reported invalid")
	}
	if (Outcome{Status: StatusFailed}).IsValid() {
		t.Fatal("failed outcome without failure reported valid")
	}
	if FailureCode(-1).String() != "invalid" || FailureCode(999).String() != "invalid" {
		t.Fatal("out of range failure code has a name")
	}
	if Status(0).String() != "invalid" || Status(3).String() != "invalid" {
		t.Fatal("unknown status has a name")
	}
	one := Version{1, 2, 3}
	negativeMajor := one
	negativeMajor.Major = -1
	negativeMinor := one
	negativeMinor.Minor = -1
	negativePatch := one
	negativePatch.Patch = -1
	if negativeMajor.Valid() || negativeMinor.Valid() || negativePatch.Valid() {
		t.Fatal("negative version reported valid")
	}
	if !one.Valid() {
		t.Fatal("version reported invalid")
	}
	if Failed(ErrNone, "subject", "detail").IsValid() {
		t.Fatal("failed outcome with ErrNone reported valid")
	}
	if Failed(FailureCode(99), "subject", "detail").IsValid() {
		t.Fatal("failed outcome with out of range code reported valid")
	}
	if (Outcome{}).IsValid() {
		t.Fatal("zero outcome reported valid")
	}
}

func TestCheckRequirementRejectsInvalidMode(t *testing.T) {
	provider := Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "cap", Mode: ModeRead},
		},
	}
	requirement := Requirement{Name: "cap", Mode: Mode(99), MinVersion: Version{1, 0, 0}}
	if outcome := CheckRequirement(requirement, provider); outcome.IsOK() {
		t.Fatal("invalid requirement mode accepted")
	}
}

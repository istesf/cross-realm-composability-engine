package xrealm

import "testing"

func TestModeEnumWrappers(t *testing.T) {
	if Mode(2).Valid() || Mode(-1).Valid() {
		t.Fatal("out of range mode reported valid")
	}
	if ModeRead.Valid() != true || ModeWrite.Valid() != true {
		t.Fatal("canonical modes must be valid")
	}
	if ModeRead.String() != "read" || ModeWrite.String() != "write" || Mode(9).String() != "invalid" {
		t.Fatal("mode names drifted")
	}
	if ModeRead.Covers(ModeWrite) {
		t.Fatal("read must not cover write")
	}
	if !ModeWrite.Covers(ModeRead) || !ModeRead.Covers(ModeRead) || !ModeWrite.Covers(ModeWrite) {
		t.Fatal("mode coverage matrix drifted")
	}
	if Mode(9).Covers(ModeRead) || ModeRead.Covers(Mode(9)) {
		t.Fatal("invalid mode covered a mode")
	}
}

func TestFailureCodeEnumWrappers(t *testing.T) {
	last := ErrManifestUnsealed
	if !last.Valid() {
		t.Fatal("last failure code reported invalid")
	}
	if FailureCode(int(last) + 1).Valid() {
		t.Fatal("failure code past the enum reported valid")
	}
	if FailureCode(-1).String() != "invalid" || FailureCode(int(last)+1).String() != "invalid" {
		t.Fatal("out of range failure code has a name")
	}
	names := []string{}
	for code := ErrNone; code <= last; code++ {
		name := code.String()
		if name == "" || name == "invalid" {
			t.Fatalf("failure code %d has no name", code)
		}
		for _, known := range names {
			if known == name {
				t.Fatalf("duplicate failure code name %q", name)
			}
		}
		names = append(names, name)
	}
}

func TestStatusEnumWrappers(t *testing.T) {
	if StatusPassed.String() != "passed" || StatusFailed.String() != "failed" {
		t.Fatal("status names drifted")
	}
	if !Passed().IsValid() || !Failed(ErrPreconditionFailed, "s", "d").IsValid() {
		t.Fatal("canonical outcomes reported invalid")
	}
	if Status(0).String() != "invalid" || Status(9).String() != "invalid" {
		t.Fatal("unknown status must degrade to invalid, not panic")
	}
	if (Outcome{Status: Status(9)}).IsValid() {
		t.Fatal("unknown status outcome reported valid")
	}
}

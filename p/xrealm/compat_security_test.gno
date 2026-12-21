package xrealm

import (
	"strings"
	"testing"
)

func TestSatisfiesPatchGate(t *testing.T) {
	provider := Version{1, 2, 0}
	if provider.Satisfies(Version{1, 2, 9}) {
		t.Fatal("provider missed the required patch")
	}
	if !provider.Satisfies(Version{1, 2, 0}) {
		t.Fatal("provider rejected at the equal version")
	}
	outcome := CheckRequirement(
		Requirement{Name: "board.post", Mode: ModeWrite, MinVersion: Version{1, 2, 9}},
		Manifest{
			Realm:    "gno.land/r/test/provider",
			Version:  Version{1, 2, 0},
			Provides: []Capability{{Name: "board.post", Mode: ModeWrite}},
		},
	)
	if outcome.IsOK() || outcome.Failure.Code != ErrVersionIncompatible {
		t.Fatalf("patch gate outcome: %v", outcome)
	}
}

func TestCheckAllFailureCodeMatrix(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "cap", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:    "gno.land/r/test/provider",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeWrite}},
	}
	if outcome := CheckAll(consumer, []Manifest{provider}); !outcome.IsOK() {
		t.Fatalf("valid pair rejected: %s", outcome.Failure.Detail)
	}
	if outcome := CheckAll(consumer, nil); outcome.Failure == nil || outcome.Failure.Code != ErrNotRegistered {
		t.Fatalf("empty provider list outcome: %v", outcome)
	}
	if outcome := CheckAll(consumer, []Manifest{provider, provider}); outcome.Failure == nil || outcome.Failure.Code != ErrRealmMismatch {
		t.Fatalf("duplicate provider outcome: %v", outcome)
	}
	if outcome := CheckAll(consumer, []Manifest{consumer}); outcome.Failure == nil || outcome.Failure.Code != ErrRealmMismatch {
		t.Fatalf("self provider outcome: %v", outcome)
	}
	broken := Manifest{
		Realm:    "gno.land/r/test/broken",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeWrite}},
	}
	broken.Provides = append(broken.Provides, Capability{Name: "cap", Mode: ModeRead})
	if outcome := CheckAll(consumer, []Manifest{broken}); outcome.Failure == nil || outcome.Failure.Code != ErrManifestInvalid {
		t.Fatalf("forged provider outcome: %v", outcome)
	}
	old := Manifest{
		Realm:    "gno.land/r/test/old",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeRead}},
	}
	if outcome := CheckAll(consumer, []Manifest{old}); outcome.Failure == nil || outcome.Failure.Code != ErrModeUnsupported {
		t.Fatalf("read-only provider outcome: %v", outcome)
	}
	absent := Manifest{
		Realm:    "gno.land/r/test/absent",
		Version:  Version{2, 0, 0},
		Provides: []Capability{{Name: "other", Mode: ModeWrite}},
	}
	if outcome := CheckAll(consumer, []Manifest{absent}); outcome.Failure == nil || outcome.Failure.Code != ErrCapabilityMissing {
		t.Fatalf("missing capability outcome: %v", outcome)
	}
}

func TestCheckRequirementRejectsInvalidEnums(t *testing.T) {
	provider := Manifest{
		Realm:    "gno.land/r/test/provider",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeRead}},
	}
	if Mode(7).String() != "invalid" {
		t.Fatal("unknown mode has a name")
	}
	if outcome := CheckRequirement(Requirement{Name: "cap", Mode: ModeWrite}, provider); outcome.Failure == nil || outcome.Failure.Code != ErrModeUnsupported {
		t.Fatalf("write requirement outcome: %v", outcome)
	}
	if outcome := CheckRequirement(Requirement{Name: "cap", Mode: Mode(7)}, provider); outcome.Failure == nil || outcome.Failure.Code != ErrModeUnsupported {
		t.Fatalf("unknown mode accepted: %v", outcome)
	}
	if outcome := CheckRequirement(Requirement{Name: "cap", Mode: Mode(7)}, provider); outcome.Failure == nil || strings.Contains(outcome.Failure.Detail, "provides") {
		t.Fatalf("unknown mode reached the provider branch: %v", outcome)
	}
	if outcome := CheckRequirement(Requirement{Name: "cap", Mode: ModeWrite, MinVersion: Version{-1, 0, 0}}, provider); outcome.Failure == nil || outcome.Failure.Code != ErrVersionIncompatible {
		t.Fatalf("negative minimum accepted: %v", outcome)
	}
}

func TestCheckAllFailurePriorityIsOrderIndependent(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "cap", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}
	missing := Manifest{
		Realm:    "gno.land/r/test/missing",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "other", Mode: ModeWrite}},
	}
	readonly := Manifest{
		Realm:    "gno.land/r/test/readonly",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeRead}},
	}
	old := Manifest{
		Realm:    "gno.land/r/test/old",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeRead}},
	}
	if outcome := CheckAll(consumer, []Manifest{missing, readonly, old}); outcome.IsOK() || outcome.Failure.Code != ErrModeUnsupported {
		t.Fatalf("mode failure must outrank missing: %v", outcome)
	}
}

func TestCheckAllRejectsInvalidManifests(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "cap", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:    "gno.land/r/test/provider",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeRead}},
	}
	badConsumer := consumer
	badConsumer.Realm = "gno.land/p/test/bad"
	if outcome := CheckAll(badConsumer, []Manifest{provider}); outcome.Failure == nil || outcome.Failure.Code != ErrManifestInvalid {
		t.Fatalf("invalid consumer accepted: %v", outcome)
	}
	badProvider := provider
	badProvider.Version = Version{0, 0, 0}
	if outcome := CheckAll(consumer, []Manifest{badProvider}); outcome.Failure == nil || outcome.Failure.Code != ErrManifestInvalid {
		t.Fatalf("invalid provider accepted: %v", outcome)
	}
	if outcome := CheckAll(consumer, []Manifest{provider}); !outcome.IsOK() {
		t.Fatalf("valid pair rejected: %s", outcome.Failure.Detail)
	}
}

func TestCheckCompatibilityRejectsSelfAndEmptyRequirements(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "cap", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:    "gno.land/r/test/provider",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "cap", Mode: ModeRead}},
	}
	empty := consumer
	empty.Requires = nil
	if outcome := CheckCompatibility(empty, provider); outcome.Failure == nil || outcome.Failure.Code != ErrCapabilityMissing {
		t.Fatalf("empty requirements outcome: %v", outcome)
	}
	self := provider
	self.Realm = consumer.Realm
	if outcome := CheckCompatibility(consumer, self); outcome.Failure == nil || outcome.Failure.Code != ErrRealmMismatch {
		t.Fatalf("self composition outcome: %v", outcome)
	}
}

func TestCheckAllAcceptsUnsortedRequirements(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "b", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
			{Name: "a", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "b", Mode: ModeRead},
			{Name: "a", Mode: ModeRead},
		},
	}
	matches, outcome := ResolveAll(consumer, []Manifest{provider})
	if !outcome.IsOK() {
		t.Fatalf("valid pair rejected: %s", outcome.Failure.Detail)
	}
	if len(matches) != 2 || matches[0].Requirement.Name != "a" || matches[1].Requirement.Name != "b" {
		t.Fatalf("matches not canonically ordered: %v", matches)
	}
}

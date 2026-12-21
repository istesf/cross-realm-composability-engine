package xrealm

import "testing"

func TestCheckCompatibility(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "board.post", Mode: ModeWrite, MinVersion: Version{1, 2, 0}},
		},
	}
	provider := Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: Version{1, 3, 0},
		Provides: []Capability{
			{Name: "board.post", Mode: ModeWrite},
		},
	}
	if outcome := CheckCompatibility(consumer, provider); !outcome.IsOK() {
		t.Fatalf("compatible pair rejected: %s", outcome.Failure.Detail)
	}
}

func TestCheckCompatibilityRejectsMissingCapability(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "board.post", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: Version{1, 3, 0},
		Provides: []Capability{
			{Name: "board.read", Mode: ModeRead},
		},
	}
	outcome := CheckCompatibility(consumer, provider)
	if outcome.IsOK() {
		t.Fatal("missing capability accepted")
	}
	if outcome.Failure.Code != ErrCapabilityMissing {
		t.Fatalf("wrong failure code: %s", outcome.Failure.Code.String())
	}
}

func TestCheckCompatibilityRejectsReadOnly(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "board.post", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: Version{1, 3, 0},
		Provides: []Capability{
			{Name: "board.post", Mode: ModeRead},
		},
	}
	outcome := CheckCompatibility(consumer, provider)
	if outcome.IsOK() {
		t.Fatal("read-only provider accepted for write requirement")
	}
	if outcome.Failure.Code != ErrModeUnsupported {
		t.Fatalf("wrong failure code: %s", outcome.Failure.Code.String())
	}
}

func TestCheckCompatibilityRejectsOldVersion(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "board.post", Mode: ModeWrite, MinVersion: Version{2, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:   "gno.land/r/test/provider",
		Version: Version{1, 9, 9},
		Provides: []Capability{
			{Name: "board.post", Mode: ModeWrite},
		},
	}
	outcome := CheckCompatibility(consumer, provider)
	if outcome.IsOK() {
		t.Fatal("old provider accepted")
	}
	if outcome.Failure.Code != ErrVersionIncompatible {
		t.Fatalf("wrong failure code: %s", outcome.Failure.Code.String())
	}
}

func TestCheckAllAcrossProviders(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "board.post", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
			{Name: "vault.deposit", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}
	first := Manifest{
		Realm:   "gno.land/r/test/board",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "board.post", Mode: ModeWrite},
		},
	}
	second := Manifest{
		Realm:   "gno.land/r/test/vault",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "vault.deposit", Mode: ModeWrite},
		},
	}
	if outcome := CheckAll(consumer, []Manifest{first, second}); !outcome.IsOK() {
		t.Fatalf("compatible providers rejected: %s", outcome.Failure.Detail)
	}
}

func TestCheckAllRejectsDuplicateProvider(t *testing.T) {
	consumer := Manifest{Realm: "gno.land/r/test/consumer", Version: Version{1, 0, 0}}
	provider := Manifest{Realm: "gno.land/r/test/provider", Version: Version{1, 0, 0}}
	outcome := CheckAll(consumer, []Manifest{provider, provider})
	if outcome.IsOK() {
		t.Fatal("duplicate provider accepted")
	}
}

func TestCheckAllRejectsEmptyRequirements(t *testing.T) {
	consumer := Manifest{Realm: "gno.land/r/test/consumer", Version: Version{1, 0, 0}}
	provider := Manifest{Realm: "gno.land/r/test/provider", Version: Version{1, 0, 0}}
	if outcome := CheckAll(consumer, []Manifest{provider}); outcome.IsOK() {
		t.Fatal("consumer without requirements accepted")
	}
}

func TestCheckAllRejectsSelfProvider(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "cap", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
		},
	}
	provider := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "cap", Mode: ModeRead},
		},
	}
	if outcome := CheckAll(consumer, []Manifest{provider}); outcome.IsOK() {
		t.Fatal("self provider accepted")
	}
}

func TestResolveAllBindsRequirements(t *testing.T) {
	consumer := Manifest{
		Realm:   "gno.land/r/test/consumer",
		Version: Version{1, 0, 0},
		Requires: []Requirement{
			{Name: "board.post", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
			{Name: "vault.deposit", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}
	first := Manifest{
		Realm:   "gno.land/r/test/board",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "board.post", Mode: ModeWrite},
		},
	}
	second := Manifest{
		Realm:   "gno.land/r/test/vault",
		Version: Version{1, 2, 0},
		Provides: []Capability{
			{Name: "vault.deposit", Mode: ModeWrite},
		},
	}
	matches, outcome := ResolveAll(consumer, []Manifest{second, first})
	if !outcome.IsOK() {
		t.Fatalf("resolve failed: %s", outcome.Failure.Detail)
	}
	if len(matches) != 2 {
		t.Fatalf("expected 2 matches, got %d", len(matches))
	}
	if matches[0].Realm != "gno.land/r/test/board" || matches[1].Realm != "gno.land/r/test/vault" {
		t.Fatalf("requirements not bound to providers: %v", matches)
	}
}


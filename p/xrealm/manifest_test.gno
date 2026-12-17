package xrealm

import "testing"

func TestVersionSatisfies(t *testing.T) {
	cases := []struct {
		provider Version
		minimum  Version
		want     bool
	}{
		{Version{1, 2, 0}, Version{1, 0, 0}, true},
		{Version{1, 0, 0}, Version{1, 2, 0}, false},
		{Version{2, 0, 0}, Version{1, 9, 9}, false},
		{Version{0, 3, 5}, Version{0, 3, 5}, true},
		{Version{0, 3, 4}, Version{0, 3, 5}, false},
		{Version{0, 4, 0}, Version{0, 3, 5}, false},
	}
	for _, testCase := range cases {
		if got := testCase.provider.Satisfies(testCase.minimum); got != testCase.want {
			t.Fatalf("%s satisfies %s: got %v want %v", testCase.provider.String(), testCase.minimum.String(), got, testCase.want)
		}
	}
}

func TestManifestSealIgnoresOrder(t *testing.T) {
	first := Manifest{
		Realm:   "gno.land/r/test/a",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "alpha", Mode: ModeWrite},
			{Name: "beta", Mode: ModeRead},
		},
		Requires: []Requirement{
			{Name: "gamma", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
			{Name: "delta", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
		},
	}.Seal()
	second := Manifest{
		Realm:   "gno.land/r/test/a",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "beta", Mode: ModeRead},
			{Name: "alpha", Mode: ModeWrite},
		},
		Requires: []Requirement{
			{Name: "delta", Mode: ModeWrite, MinVersion: Version{1, 0, 0}},
			{Name: "gamma", Mode: ModeRead, MinVersion: Version{1, 0, 0}},
		},
	}.Seal()
	if first.Hash != second.Hash {
		t.Fatalf("hash depends on order: %s != %s", first.Hash, second.Hash)
	}
	if !first.IsSealed() {
		t.Fatal("sealed manifest reports unsealed")
	}
}

func TestManifestCanonicalIsInjective(t *testing.T) {
	first := Manifest{
		Realm:   "gno.land/r/test/a",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "x", Mode: ModeRead},
			{Name: "y", Mode: ModeRead},
		},
	}.Seal()
	second := Manifest{
		Realm:   "gno.land/r/test/a",
		Version: Version{1, 0, 0},
		Provides: []Capability{
			{Name: "x:read|y", Mode: ModeRead},
		},
	}.Seal()
	if first.Hash == second.Hash {
		t.Fatal("manifest canonical collision: separator in capability name")
	}
}

func TestManifestRejectsInvalid(t *testing.T) {
	cases := []Manifest{
		{Realm: "gno.land/p/test/a", Version: Version{1, 0, 0}},
		{Realm: "gno.land/r/test/a", Version: Version{0, 0, 0}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Provides: []Capability{{Name: "", Mode: ModeRead}}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Provides: []Capability{
			{Name: "alpha", Mode: ModeRead},
			{Name: "alpha", Mode: ModeWrite},
		}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Requires: []Requirement{
			{Name: "beta", Mode: ModeRead, MinVersion: Version{0, 0, 0}},
		}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Provides: []Capability{{Name: "bad name", Mode: ModeRead}}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Provides: []Capability{{Name: "bad|name", Mode: ModeRead}}},
		{Realm: "gno.land/r/test/A", Version: Version{1, 0, 0}, Provides: []Capability{{Name: "ok", Mode: ModeRead}}},
		{Realm: "gno.land/r/test/a b", Version: Version{1, 0, 0}, Provides: []Capability{{Name: "ok", Mode: ModeRead}}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Provides: []Capability{{Name: "ok", Mode: Mode(99)}}},
		{Realm: "gno.land/r/test/a", Version: Version{-1, 0, 0}, Provides: []Capability{{Name: "ok", Mode: ModeRead}}},
	}
	for _, manifest := range cases {
		if outcome := manifest.Validate(); outcome.IsOK() {
			t.Fatalf("invalid manifest accepted: %s", manifest.Realm)
		}
	}
}

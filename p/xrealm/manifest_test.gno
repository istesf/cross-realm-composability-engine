package xrealm

import (
	"strconv"
	"strings"
	"testing"
)

func TestVersionSatisfies(t *testing.T) {
	cases := []struct {
		provider Version
		minimum  Version
		want     bool
	}{
		{Version{1, 2, 0}, Version{1, 0, 0}, true},
		{Version{1, 2, 0}, Version{1, 2, 9}, false},
		{Version{1, 2, 9}, Version{1, 2, 9}, true},
		{Version{1, 3, 0}, Version{1, 2, 9}, true},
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

func TestEncodeFieldIsInjective(t *testing.T) {
	cases := []struct {
		value string
		want  string
	}{
		{"a|b", "a%7Cb"},
		{"a:b", "a%3Ab"},
		{"a%b", "a%25b"},
		{"a%7Cb", "a%257Cb"},
	}
	for _, testCase := range cases {
		if got := encodeField(testCase.value); got != testCase.want {
			t.Fatalf("encodeField(%q): got %q want %q", testCase.value, got, testCase.want)
		}
	}
	if encodeField("a|b") == encodeField("a")+"|"+encodeField("b") {
		t.Fatal("encodeField does not escape separators")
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
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Requires: []Requirement{
			{Name: "beta", Mode: ModeRead, MinVersion: Version{-1, 0, 0}},
		}},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Provides: manyCapabilities(maxProvidedCapabilities + 1)},
		{Realm: "gno.land/r/test/a", Version: Version{1, 0, 0}, Requires: manyRequirements(maxRequiredCapabilities + 1)},
	}
	for _, manifest := range cases {
		if outcome := manifest.Validate(); outcome.IsOK() {
			t.Fatalf("invalid manifest accepted: %s", manifest.Realm)
		}
	}
}

func TestManifestAcceptsCapabilityLimits(t *testing.T) {
	manifest := Manifest{
		Realm:    "gno.land/r/test/a",
		Version:  Version{1, 0, 0},
		Provides: manyCapabilities(maxProvidedCapabilities),
		Requires: manyRequirements(maxRequiredCapabilities),
	}
	if outcome := manifest.Validate(); !outcome.IsOK() {
		t.Fatalf("manifest at the capability limit rejected: %s", outcome.Failure.Detail)
	}
}

func TestManifestRejectsLaxRealmPaths(t *testing.T) {
	cases := []string{
		"gno.land/r/../test",
		"gno.land/r//test",
		"gno.land/r/test/",
		"gno.land/r/.",
		"gno.land/r/test/./sub",
		"gno.land/r/",
		"gno.land/r/" + strings.Repeat("a", 161),
	}
	for _, realm := range cases {
		manifest := Manifest{Realm: RealmPath(realm), Version: Version{1, 0, 0}, Provides: []Capability{{Name: "ok", Mode: ModeRead}}}
		if outcome := manifest.Validate(); outcome.IsOK() {
			t.Fatalf("lax realm path accepted: %q", realm)
		}
	}
}

func TestManifestAcceptsValid(t *testing.T) {
	manifest := Manifest{
		Realm:    "gno.land/r/test/a",
		Version:  Version{1, 2, 3},
		Provides: []Capability{{Name: "alpha", Mode: ModeWrite}},
		Requires: []Requirement{{Name: "beta", Mode: ModeRead, MinVersion: Version{1, 2, 9}}},
	}
	if outcome := manifest.Validate(); !outcome.IsOK() {
		t.Fatalf("valid manifest rejected: %s", outcome.Failure.Detail)
	}
	bounded := manifest
	bounded.Realm = RealmPath("gno.land/r/" + strings.Repeat("a", 149))
	if outcome := bounded.Validate(); !outcome.IsOK() {
		t.Fatalf("manifest at the path limit rejected: %s", outcome.Failure.Detail)
	}
}

func TestManifestTamperBreaksSeal(t *testing.T) {
	sealed := Manifest{
		Realm:    "gno.land/r/test/a",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "alpha", Mode: ModeWrite}},
	}.Seal()
	if !sealed.IsSealed() {
		t.Fatal("sealed manifest reports unsealed")
	}
	tamperVersion := sealed
	tamperVersion.Version = Version{1, 0, 1}
	if tamperVersion.IsSealed() {
		t.Fatal("version tamper keeps the seal")
	}
	tamperRealm := sealed
	tamperRealm.Realm = "gno.land/r/test/b"
	if tamperRealm.IsSealed() {
		t.Fatal("realm tamper keeps the seal")
	}
	tamperProvides := sealed
	tamperProvides.Provides = []Capability{{Name: "alpha", Mode: ModeRead}}
	if tamperProvides.IsSealed() {
		t.Fatal("provides tamper keeps the seal")
	}
	tamperRequires := sealed
	tamperRequires.Requires = []Requirement{{Name: "beta", Mode: ModeRead, MinVersion: Version{1, 0, 0}}}
	if tamperRequires.IsSealed() {
		t.Fatal("requires tamper keeps the seal")
	}
}

func TestManifestSealPanicsOnInvalid(t *testing.T) {
	defer func() {
		if recover() == nil {
			t.Fatal("sealing an invalid manifest does not panic")
		}
	}()
	Manifest{
		Realm:    "gno.land/r/test/a",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "alpha", Mode: ModeRead}, {Name: "alpha", Mode: ModeWrite}},
	}.Seal()
}

func TestManifestCloneIsIsolated(t *testing.T) {
	sealed := Manifest{
		Realm:    "gno.land/r/test/a",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "alpha", Mode: ModeWrite}},
		Requires: []Requirement{{Name: "beta", Mode: ModeRead, MinVersion: Version{1, 0, 0}}},
	}.Seal()
	clone := sealed.Clone()
	clone.Provides[0].Mode = ModeRead
	clone.Requires[0].MinVersion = Version{9, 9, 9}
	if sealed.Provides[0].Mode != ModeWrite {
		t.Fatal("clone mutates the original provides")
	}
	if sealed.Requires[0].MinVersion != (Version{1, 0, 0}) {
		t.Fatal("clone mutates the original requires")
	}
	if !sealed.IsSealed() {
		t.Fatal("clone mutation breaks the original seal")
	}
}

func TestManifestGoldenHash(t *testing.T) {
	sealed := Manifest{
		Realm:    "gno.land/r/test/a",
		Version:  Version{1, 0, 0},
		Provides: []Capability{{Name: "alpha", Mode: ModeWrite}},
	}.Seal()
	if sealed.Hash != Hash(goldenManifestHash) {
		t.Fatalf("manifest hash canon drifted: %s", sealed.Hash)
	}
}

const goldenManifestHash = "5afbdb653b4006a418f5817a14c1fcb372a701e07410daacf4eff08caf216ac9"

func manyCapabilities(count int) []Capability {
	values := []Capability{}
	for index := 0; index < count; index++ {
		values = append(values, Capability{Name: CapabilityID("cap" + strconv.Itoa(index)), Mode: ModeRead})
	}
	return values
}

func manyRequirements(count int) []Requirement {
	values := []Requirement{}
	for index := 0; index < count; index++ {
		values = append(values, Requirement{
			Name:       CapabilityID("req" + strconv.Itoa(index)),
			Mode:       ModeRead,
			MinVersion: Version{1, 0, 0},
		})
	}
	return values
}

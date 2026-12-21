package xrealm

import "testing"

func TestEncodeFieldRejectsAmbiguousForms(t *testing.T) {
	inputs := []string{"", "%", "%25", "%7C", "%3A", "|", ":", "a|b", "a:b", "a%b", "a%7Cb", "a%25b", "gno.land/r/test/a", "безопасно"}
	seen := []string{}
	for _, input := range inputs {
		encoded := encodeField(input)
		for _, known := range seen {
			if known == encoded {
				t.Fatalf("encodeField collision for %q", input)
			}
		}
		seen = append(seen, encoded)
	}
	if encodeField("|") == encodeField("%7C") || encodeField(":") == encodeField("%3A") || encodeField("%") == encodeField("%25") {
		t.Fatal("encodeField does not escape separators or escape prefixes")
	}
}

func TestIdentityHelpersProduceInjectiveText(t *testing.T) {
	if encodeRealmPath("gno.land/r/test/a") != encodeField("gno.land/r/test/a") {
		t.Fatal("realm helper changed encoding")
	}
	if encodeCapabilityID("cap|name") != encodeField("cap|name") {
		t.Fatal("capability helper changed encoding")
	}
	if encodeHash("hash") != encodeField("hash") {
		t.Fatal("hash helper changed encoding")
	}
	if encodeSubject("sub|ject") != encodeField("sub|ject") || encodeDetail("de:tail") != encodeField("de:tail") {
		t.Fatal("failure helpers changed encoding")
	}
}

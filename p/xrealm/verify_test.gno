package xrealm

import "testing"

func snapshotOf(version Version, values []Metric) Snapshot {
	return Snapshot{Version: version, Metrics: values}
}

func TestVerifyAcceptsExactDelta(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}, {Key: "balance", Value: 10}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 4}, {Key: "balance", Value: 10}})
	expected := []Delta{{Key: "posts", Value: 1}}
	if outcome := Verify(before, after, expected); !outcome.IsOK() {
		t.Fatalf("valid delta rejected: %s", outcome.Failure.Detail)
	}
}

func TestVerifyRejectsUnexpectedChange(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}, {Key: "balance", Value: 10}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 4}, {Key: "balance", Value: 9}})
	expected := []Delta{{Key: "posts", Value: 1}}
	outcome := Verify(before, after, expected)
	if outcome.IsOK() {
		t.Fatal("unexpected change accepted")
	}
	if outcome.Failure.Code != ErrPostconditionFailed {
		t.Fatalf("wrong failure code: %s", outcome.Failure.Code.String())
	}
}

func TestVerifyRejectsMissingChange(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	expected := []Delta{{Key: "posts", Value: 1}}
	if outcome := Verify(before, after, expected); outcome.IsOK() {
		t.Fatal("missing change accepted")
	}
}

func TestVerifyRejectsVersionChange(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{2, 0, 0}, []Metric{{Key: "posts", Value: 4}})
	expected := []Delta{{Key: "posts", Value: 1}}
	if outcome := Verify(before, after, expected); outcome.IsOK() {
		t.Fatal("version change accepted")
	}
}

func TestDiffReportsRemovedMetric(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{})
	deltas, outcome := Diff(before, after)
	if !outcome.IsOK() {
		t.Fatalf("diff failed: %s", outcome.Failure.Detail)
	}
	if len(deltas) != 1 || deltas[0].Key != "posts" || deltas[0].Value != -3 {
		t.Fatalf("unexpected deltas: %v", deltas)
	}
}

func TestSnapshotRejectsDuplicateKeys(t *testing.T) {
	snapshot := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 1}, {Key: "posts", Value: 2}})
	if outcome := snapshot.Validate(); outcome.IsOK() {
		t.Fatal("duplicate metric accepted")
	}
}

func TestVerifyRejectsEmptyProof(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{})
	after := snapshotOf(Version{1, 0, 0}, []Metric{})
	if outcome := Verify(before, after, nil); outcome.IsOK() {
		t.Fatal("empty snapshots accepted as proof")
	}
}

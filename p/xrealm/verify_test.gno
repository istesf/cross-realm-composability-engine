package xrealm

import (
	"strconv"
	"testing"
)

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
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}, {Key: "keep", Value: 1}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "keep", Value: 1}})
	deltas, outcome := Diff(before, after)
	if !outcome.IsOK() {
		t.Fatalf("diff failed: %s", outcome.Failure.Detail)
	}
	if len(deltas) != 1 || deltas[0].Key != "posts" || deltas[0].Value != -3 {
		t.Fatalf("unexpected deltas: %v", deltas)
	}
}

func TestDiffReportsZeroMetricCompositionChange(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 0}, {Key: "keep", Value: 1}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "keep", Value: 1}})
	deltas, outcome := Diff(before, after)
	if !outcome.IsOK() {
		t.Fatalf("diff failed: %s", outcome.Failure.Detail)
	}
	if len(deltas) != 1 || deltas[0].Key != "posts" || deltas[0].Value != 0 {
		t.Fatalf("zero metric composition change is invisible: %v", deltas)
	}
	if outcome := Verify(before, after, deltas); !outcome.IsOK() {
		t.Fatalf("composition change rejected: %s", outcome.Failure.Detail)
	}
}

func TestDiffRejectsEmptySnapshot(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{})
	if _, outcome := Diff(before, after); outcome.IsOK() {
		t.Fatal("empty snapshot accepted by diff")
	}
}

func TestDiffRejectsOverflow(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: -1}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: maxInt64Value}})
	if _, outcome := Diff(before, after); outcome.IsOK() {
		t.Fatal("overflowing delta accepted")
	}
}

func TestVerifyRejectsEmptyExpected(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	if outcome := Verify(before, after, nil); outcome.IsOK() {
		t.Fatal("empty expected deltas accepted as proof")
	}
}

func TestVerifyRejectsWrongDeltaValue(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 4}})
	expected := []Delta{{Key: "posts", Value: 2}}
	outcome := Verify(before, after, expected)
	if outcome.IsOK() {
		t.Fatal("wrong delta value accepted")
	}
	if outcome.Failure.Detail != "expected 2, got 1" {
		t.Fatalf("unexpected message: %s", outcome.Failure.Detail)
	}
}

func TestDiffReportsAddedMetric(t *testing.T) {
	before := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	after := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}, {Key: "likes", Value: 1}})
	deltas, outcome := Diff(before, after)
	if !outcome.IsOK() {
		t.Fatalf("diff failed: %s", outcome.Failure.Detail)
	}
	if len(deltas) != 1 || deltas[0].Key != "likes" || deltas[0].Value != 1 {
		t.Fatalf("added metric invisible: %v", deltas)
	}
}

func TestSnapshotHashGolden(t *testing.T) {
	snapshot := snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}})
	hash := SnapshotHash(snapshot)
	if hash != Hash("80197670099a04170305c55dc0e4c8b7232ce636adfa7869c33bd22b95421c31") {
		t.Fatalf("snapshot hash canon drifted: %s", hash)
	}
}

func TestSnapshotHashInjective(t *testing.T) {
	first := SnapshotHash(snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 3}}))
	second := SnapshotHash(snapshotOf(Version{1, 0, 0}, []Metric{{Key: "posts", Value: 4}}))
	third := SnapshotHash(snapshotOf(Version{1, 0, 1}, []Metric{{Key: "posts", Value: 3}}))
	if first == second || first == third || second == third {
		t.Fatal("snapshot hash collision between distinct snapshots")
	}
}

func TestCheckSnapshotVersionRejectsMismatch(t *testing.T) {
	snapshot := snapshotOf(Version{1, 2, 0}, []Metric{{Key: "posts", Value: 3}})
	if outcome := CheckSnapshotVersion(snapshot, Version{1, 0, 0}); outcome.IsOK() {
		t.Fatal("version mismatch accepted")
	}
	if outcome := CheckSnapshotVersion(snapshot, Version{1, 2, 0}); !outcome.IsOK() {
		t.Fatal("matching version rejected")
	}
}

func TestSnapshotRejectsTooManyMetrics(t *testing.T) {
	if outcome := snapshotOf(Version{1, 0, 0}, manyMetrics(maxSnapshotMetrics)).Validate(); !outcome.IsOK() {
		t.Fatalf("snapshot at the metric limit rejected: %s", outcome.Failure.Detail)
	}
	if outcome := snapshotOf(Version{1, 0, 0}, manyMetrics(maxSnapshotMetrics+1)).Validate(); outcome.IsOK() {
		t.Fatal("snapshot above the metric limit accepted")
	}
}

func manyMetrics(count int) []Metric {
	metrics := []Metric{}
	for index := 0; index < count; index++ {
		metrics = append(metrics, Metric{Key: "metric" + strconv.Itoa(index), Value: int64(index)})
	}
	return metrics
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

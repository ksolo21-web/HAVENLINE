"""Isolated fake-backend admission study. No real identities or transport."""
from collections import defaultdict
from dataclasses import dataclass, replace
import unittest

# Synthetic thresholds for boundary tests, NOT game or service defaults.
LIMIT = {"sign_in": 3, "new_guest": 2, "profile": 3, "read": 3, "save": 2,
         "server_now": 3, "delete_self": 1, "health": 1}
WINDOW = 60
MAX_FIXTURE_CAP = 8 * 60 * 2


@dataclass(frozen=True)
class Checkpoint:
    revision: int = 0
    level: int = 1
    stock: int = 2
    accepted_at: int = 1


class MockAdmission:
    """One serialized in-memory decision; no authentication or persistence."""

    def __init__(self):
        self.high_water = 0
        self.counts = defaultdict(int)
        self.sessions = {}
        self.checkpoints = {}
        self.holds = set()

    def decide(self, action, now, *, subject="fixture-A", epoch=None,
               verified=False, integrity=False, revision=0, level=1, stock=2,
               output_cap=6, cached_clock=False):
        if action not in LIMIT:
            return "unknown"
        if (cached_clock is not False or type(now) is not int or now < 1
                or now < self.high_water):
            return "clock_rejected"
        # The capacity is supplied by the fixture server, never by save payload.
        if action == "save" and (type(output_cap) is not int
                                 or not 0 <= output_cap <= MAX_FIXTURE_CAP):
            return "capacity_unverified"
        self.high_water = now
        # Subject is a trusted synthetic principal for auth and a trusted
        # synthetic admission bucket for new guests. Never client input.
        if verified is not True:
            return "unverified"
        if action not in ("sign_in", "new_guest") and (
                type(epoch) is not int or self.sessions.get(subject) != epoch):
            return "unverified"
        key = (action, subject, now // WINDOW)
        if self.counts[key] >= LIMIT[action]:
            return "rate_limited"
        self.counts[key] += 1
        if action in ("sign_in", "save") and integrity is not True:
            return "integrity_required"
        if action == "sign_in":
            if type(epoch) is not int or epoch <= self.sessions.get(subject, 0):
                return "unverified"
            self.sessions[subject] = epoch
            self.checkpoints.setdefault(subject, Checkpoint())
            return "admitted"
        if action != "save":
            # Never executes a side effect, even for delete/new guest.
            return "admitted"
        if subject in self.holds:
            return "held"
        old = self.checkpoints[subject]
        if type(revision) is not int or revision != old.revision:
            return "stale"
        if type(level) is not int or type(stock) is not int or stock < 0:
            return "invalid_shape"
        # Model checks only; cannot attest actual gathering/building activity.
        elapsed = min(now - old.accepted_at, 8 * 3600)
        if (level < old.level or level > old.level + 1
                or now <= old.accepted_at
                or stock - old.stock > min(2 * (elapsed // 60), output_cap)):
            self.holds.add(subject)
            return "held"
        self.checkpoints[subject] = Checkpoint(old.revision + 1, level, stock, now)
        return "admitted"


class AdmissionTests(unittest.TestCase):
    def setUp(self):
        self.service = MockAdmission()

    def call(self, action, t=61, **params):
        args = dict(epoch=1, verified=True, integrity=True)
        return self.service.decide(action, t, **(args | params))

    def login(self, t=61, **params):
        self.assertEqual(self.call("sign_in", t, **params), "admitted")

    def test_all_known_functions_have_finite_separate_budgets(self):
        for action in ("profile", "read", "server_now", "delete_self", "health"):
            with self.subTest(action=action):
                self.service = MockAdmission()
                self.login()
                for _ in range(LIMIT[action]):
                    self.assertEqual(self.call(action), "admitted")
                self.assertEqual(self.call(action), "rate_limited")
                self.assertEqual(self.call("new_guest"), "admitted")
                self.assertEqual(self.call(action, 120), "admitted")

    def test_sign_in_integrity_failure_stays_unbound_and_counts(self):
        for _ in range(3):
            self.assertEqual(self.call("sign_in", integrity=False), "integrity_required")
        self.assertEqual(self.call("sign_in"), "rate_limited")
        self.assertEqual(self.call("profile"), "unverified")
        self.login(120)
        self.assertEqual(self.call("profile", 120), "admitted")

    def test_new_guest_limit_is_bound_to_separate_trusted_buckets(self):
        for _ in range(2):
            self.assertEqual(self.call("new_guest"), "admitted")
        self.assertEqual(self.call("new_guest"), "rate_limited")
        self.assertEqual(self.call("new_guest", subject="fixture-B"), "admitted")
        self.assertEqual(self.service.sessions, {})
        self.assertEqual(self.service.checkpoints, {})

    def test_save_rate_limit_preserves_checkpoint_and_reauth_cannot_clear_budget(self):
        self.login()
        self.assertEqual(self.call("save", stock=4), "admitted")
        self.assertEqual(self.call("save", revision=1, integrity=False), "integrity_required")
        self.login(epoch=2)
        held = self.service.checkpoints["fixture-A"]
        self.assertEqual(self.call("save", revision=1, epoch=2), "rate_limited")
        self.assertEqual(self.service.checkpoints["fixture-A"], held)
        self.assertEqual(self.call("save", 121, revision=1, stock=6, epoch=2), "admitted")
        self.assertEqual(self.service.checkpoints["fixture-A"], replace(held, revision=2, stock=6, accepted_at=121))

    def test_stale_epoch_and_wrong_subject_do_not_change_checkpoint(self):
        self.login()
        self.login(epoch=2)
        self.assertEqual(self.call("save"), "unverified")
        self.assertEqual(self.call("save", subject="fixture-B", epoch=2), "unverified")
        self.assertEqual(self.service.checkpoints, {"fixture-A": Checkpoint()})

    def test_held_save_does_not_change_checkpoint_or_auto_ban(self):
        self.login()
        old = self.service.checkpoints["fixture-A"]
        self.assertEqual(self.call("save", 61, stock=5), "held")
        self.assertEqual(self.call("read", 61), "admitted")
        self.login(120, epoch=2)
        self.assertEqual(self.call("save", 120, stock=3, epoch=2), "held")
        self.assertEqual(self.service.checkpoints["fixture-A"], old)
        self.login(120, subject="fixture-B")
        self.assertEqual(self.call("save", 120, stock=3, subject="fixture-B"), "admitted")

    def test_skipped_levels_and_building_output_bound_are_distinct_holds(self):
        for fields in ({"level": 3, "stock": 2}, {"level": 2, "stock": 5, "output_cap": 2}):
            with self.subTest(fields=fields):
                self.service = MockAdmission()
                self.login()
                self.assertEqual(self.call("save", 241, **fields), "held")
                self.assertEqual(self.service.checkpoints["fixture-A"], Checkpoint())

    def test_state_unchanged_on_wrong_revision_and_bool_stock(self):
        self.login()
        self.assertEqual(self.call("save", revision=1), "stale")
        self.assertEqual(self.call("save", stock=True), "invalid_shape")
        self.assertEqual(self.service.checkpoints["fixture-A"], Checkpoint())
        self.assertEqual(self.service.holds, set())

    def test_clock_is_uncached_and_monotonic(self):
        self.login(121)
        self.assertEqual(self.call("server_now", 122, cached_clock=True), "clock_rejected")
        self.assertEqual(self.call("save", 120), "clock_rejected")
        self.assertEqual(self.call("server_now", True), "clock_rejected")
        self.assertEqual(self.service.high_water, 121)
        self.assertEqual(self.service.checkpoints["fixture-A"], Checkpoint())

    def test_elapsed_cap_for_large_time_sample(self):
        self.login()
        self.assertEqual(self.call("save", 40000, stock=963, output_cap=MAX_FIXTURE_CAP), "held")
        self.assertEqual(self.service.checkpoints["fixture-A"], Checkpoint())

    def test_malformed_capacity_preserves_all_admission_state(self):
        self.login()
        old = self.service.checkpoints.copy()
        counts = self.service.counts.copy()
        for value in (None, True, False, [], {}, "6", 2.5, float("nan"), -1, MAX_FIXTURE_CAP + 1):
            with self.subTest(value=value):
                self.assertEqual(self.call("save", 62, stock=999, output_cap=value),
                                 "capacity_unverified")
                self.assertEqual(self.service.checkpoints, old)
                self.assertEqual(self.service.counts, counts)
                self.assertEqual(self.service.holds, set())
                self.assertEqual(self.service.high_water, 61)
        self.assertEqual(self.call("save", 62, output_cap=0), "admitted")

    def test_malformed_verification_or_cache_markers_do_not_admit_work(self):
        self.login()
        for marker, reason in (("verified", "unverified"),
                               ("cached_clock", "clock_rejected")):
            for value in (None, 0, 1, "", "true", [], {}):
                with self.subTest(marker=marker, value=value):
                    self.assertEqual(self.call("save", **{marker: value}), reason)
                    self.assertEqual(self.service.checkpoints, {"fixture-A": Checkpoint()})
                    self.assertEqual(self.service.counts.get(("save", "fixture-A", 1), 0), 0)
                    self.assertEqual(self.service.holds, set())

    def test_unknown_operation_and_guest_attempt_cannot_create_account(self):
        self.assertEqual(self.call("invented"), "unknown")
        self.assertEqual(self.call("new_guest", verified=False), "unverified")
        self.assertEqual(self.service.sessions, {})
        self.assertEqual(self.service.checkpoints, {})


if __name__ == "__main__":
    unittest.main()

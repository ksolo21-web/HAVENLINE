"""Offline World 1 contract witness. Not a verifier for live identity or billing."""

from dataclasses import dataclass, replace
import unittest


SIGNATURE_CATEGORIES = ("pet_look", "vehicle_paint", "camp_theme")
SURFACES = ("profile", "shared_moment")
OWNER_SLOTS = ("OWNER_PRIMARY", "OWNER_SECONDARY")


@dataclass(frozen=True)
class VerifiedFixtureBinding:
    # This stand-in represents an already authenticated server decision.
    # No account identifiers, OAuth claims, or client persistence.
    slot: str
    session_revision: int
    active: bool = True
    designation_revision: int = 1
    granted_signatures: tuple[str, ...] = ()
    equipped_signatures: tuple[str, ...] = ()


@dataclass(frozen=True)
class FixtureServerPolicy:
    # Models one private designation; the actual owner slot is never selected here.
    designated_slot: str
    designation_revision: int = 1


class CreatorFixture:
    def __init__(self, binding: VerifiedFixtureBinding | None, session_revision: int,
                 policy: FixtureServerPolicy):
        self._binding = binding
        self._session_revision = session_revision
        self._policy = policy

    def role(self):
        binding = self._binding
        if (binding is not None and binding.active
                and binding.session_revision == self._session_revision
                and binding.slot in OWNER_SLOTS):
            return "GAME_MASTER"
        return "PLAYER"

    def _is_creator(self):
        return (self.role() == "GAME_MASTER"
                and self._binding.slot == self._policy.designated_slot
                and self._binding.designation_revision == self._policy.designation_revision)

    def public_projection(self, surface):
        # Review an allowlisted payload rather than serializing account or session data.
        if surface not in SURFACES or not self._is_creator():
            return {}
        return {"title": "Creator", "equipped_signature_categories": [
            kind for kind in SIGNATURE_CATEGORIES
            if kind in self._binding.granted_signatures and kind in self._binding.equipped_signatures
        ]}

    def eligible_for_signature(self, category, route):
        # Signatures are outside the store and nontransferable even for the creator.
        # Client save restore cannot mint entitlement; server reconciliation is separate.
        return self._is_creator() and category in SIGNATURE_CATEGORIES and route == "creator_grant"


class CreatorScopeTests(unittest.TestCase):
    def setUp(self):
        self.primary = VerifiedFixtureBinding("OWNER_PRIMARY", 3)
        self.secondary = VerifiedFixtureBinding("OWNER_SECONDARY", 3)
        self.policy = FixtureServerPolicy("OWNER_PRIMARY")

    def fixture(self, binding, revision):
        return CreatorFixture(binding, revision, self.policy)

    def test_equal_gm_role_but_one_creator(self):
        primary, secondary = self.fixture(self.primary, 3), self.fixture(self.secondary, 3)
        self.assertEqual([primary.role(), secondary.role()], ["GAME_MASTER", "GAME_MASTER"])
        self.assertEqual(primary.public_projection("profile")["title"], "Creator")
        self.assertEqual(secondary.public_projection("profile"), {})

    def test_shared_moment_exposes_public_fields_only(self):
        binding = replace(self.primary, granted_signatures=("camp_theme", "unrecognized"),
                          equipped_signatures=("camp_theme", "unrecognized", "camp_theme", "vehicle_paint"))
        data = self.fixture(binding, 3).public_projection("shared_moment")
        self.assertEqual(data, {"title": "Creator", "equipped_signature_categories": ["camp_theme"]})
        self.assertNotIn("OWNER_PRIMARY", repr(data))

    def test_unknown_surface_does_not_receive_creator_metadata(self):
        self.assertEqual(self.fixture(self.primary, 3).public_projection("economy_analytics"), {})

    def test_account_switch_removes_title_in_both_surfaces(self):
        switched = self.fixture(None, 4)
        self.assertTrue(all(switched.public_projection(surface) == {} for surface in SURFACES))

    def test_previous_session_binding_is_stale(self):
        stale = self.fixture(self.primary, 4)
        self.assertEqual(stale.role(), "PLAYER")
        self.assertEqual(stale.public_projection("profile"), {})
        self.assertFalse(stale.eligible_for_signature("pet_look", "creator_grant"))

    def test_creator_resolves_again_after_verified_reauthentication(self):
        resolved = self.fixture(replace(self.primary, session_revision=4), 4)
        self.assertEqual(resolved.public_projection("profile")["title"], "Creator")

    def test_revoked_binding_blocks_presence_and_signature(self):
        revoked = self.fixture(replace(self.primary, active=False), 3)
        self.assertEqual(revoked.public_projection("shared_moment"), {})
        self.assertFalse(revoked.eligible_for_signature("camp_theme", "creator_grant"))

    def test_unknown_or_public_role_is_never_an_owner(self):
        for slot in ("PUBLIC_MAX_VIP", "UNRECOGNIZED", ""):
            fixture = self.fixture(VerifiedFixtureBinding(slot, 3), 3)
            self.assertEqual(fixture.role(), "PLAYER")
            self.assertFalse(fixture.eligible_for_signature("vehicle_paint", "creator_grant"))

    def test_creator_may_receive_exactly_three_signature_categories(self):
        fixture = self.fixture(self.primary, 3)
        for item in SIGNATURE_CATEGORIES:
            self.assertTrue(fixture.eligible_for_signature(item, "creator_grant"))
        self.assertFalse(fixture.eligible_for_signature("unrecognized", "creator_grant"))

    def test_signatures_cannot_be_bought_or_transferred_even_by_creator(self):
        fixture = self.fixture(self.primary, 3)
        for category in SIGNATURE_CATEGORIES:
            for route in ("store_purchase", "GM_ZERO_COST_CLAIM", "transfer", "save_restore"):
                self.assertFalse(fixture.eligible_for_signature(category, route))

    def test_second_gm_and_player_are_not_eligible_for_signature(self):
        for binding in (self.secondary, None):
            fixture = self.fixture(binding, 3)
            for category in SIGNATURE_CATEGORIES:
                self.assertFalse(fixture.eligible_for_signature(category, "creator_grant"))

    def test_unconfirmed_equipment_does_not_project_or_grant_signature(self):
        fixture = self.fixture(replace(self.primary, equipped_signatures=SIGNATURE_CATEGORIES), 3)
        self.assertEqual(fixture.public_projection("profile"), {"title": "Creator", "equipped_signature_categories": []})

    def test_fixture_designation_is_independent_of_slot_order(self):
        policy = FixtureServerPolicy("OWNER_SECONDARY")
        first = CreatorFixture(self.primary, 3, policy)
        second = CreatorFixture(self.secondary, 3, policy)
        self.assertEqual(first.role(), second.role())
        self.assertFalse(first.eligible_for_signature("camp_theme", "creator_grant"))
        self.assertTrue(second.eligible_for_signature("camp_theme", "creator_grant"))

    def test_stale_designation_cannot_cross_into_a_fresh_gm_session(self):
        policy = FixtureServerPolicy("OWNER_SECONDARY", designation_revision=2)
        second = replace(self.secondary, session_revision=4)
        fixture = CreatorFixture(second, 4, policy)
        self.assertEqual(fixture.role(), "GAME_MASTER")
        self.assertEqual(fixture.public_projection("shared_moment"), {})
        self.assertFalse(fixture.eligible_for_signature("pet_look", "creator_grant"))
        refreshed = CreatorFixture(replace(second, designation_revision=2), 4, policy)
        self.assertEqual(refreshed.public_projection("shared_moment")["title"], "Creator")

    def test_missing_designation_denies_creator_scope_without_removing_gm_role(self):
        fixture = CreatorFixture(self.primary, 3, FixtureServerPolicy(""))
        self.assertEqual(fixture.role(), "GAME_MASTER")
        self.assertEqual(fixture.public_projection("profile"), {})
        self.assertFalse(fixture.eligible_for_signature("camp_theme", "creator_grant"))


if __name__ == "__main__":
    unittest.main(verbosity=2)

# Game Master and Creator: World 1 handoff

Draft contract. This document and the offline fixture never bind accounts, activate purchases, or select art. The repository's `Docs/Production/GAME_MASTER_ACCOUNT_STANDARD.md` and corresponding policy remain the authority for the Game Master baseline.

## Roles and server data

- Keep exactly two privately bound Game Master slots. Both inherit maximum public VIP benefits, including the largest public free-finish window, plus unlimited loadouts and the independent crown, title, nameplate, and aura controls. Maintain the harder server-selected GM_CHALLENGE for authorized Game Masters; normal play remains unchanged.
- Continue to permit zero-cost claims for every approved store SKU on both slots. These are audited internal grants with replay protection, not Play billing receipts or purchases. Keep them out of ordinary revenue and competition. The platform keeps the existing separately authorized, step-up and audited admin console.
- Creator is a distinct designation assigned to one verified owner slot server-side. Slot number alone does not grant it. Verify session, current slot binding, designation revision, active grant and current equipment before projection. Maintain uniqueness for the current designation and fail closed if its decision is unavailable or inconsistent.
- A public profile or shared moment may include the fixed title `Creator` and only authorized, equipped signature appearances via a versioned public allowlist. Do not serialize private slot names, emails, provider subjects, account IDs, sessions, role bindings or internal audit references. Resolve fresh presentation state after account switching, reauthentication and revocation. Shared cards should use a fresh projection; an already exported image cannot be recalled.
- Pet look, vehicle paint and camp theme are three exclusive cosmetic categories outside the store, including its GM claims. No sale, gifting, transfer, lending, cross-account equip, gameplay benefit or entitlement minting from local save restore. Verified server ownership may reconcile on reinstall; receipt/action scope must never be inferred from inventory or the viewer's identity. Do not unlock a pet, vehicle or camp tier by granting its look.
- Written briefs only. No final art, model reservations or assets are approved here. Use the same stylized 3D PBR direction as Havenline. Loom provides finals; owner chooses among concepts below.

## Signature concepts

| Slot | Concept A | Concept B |
| --- | --- | --- |
| Pet look | **Embercrest:** midnight-blue harness, copper leaf badge, and warm quilted lining. | **Snowkeeper:** pale blue scarf and deep-oak pack patches with a small crossed-stitch motif. |
| Vehicle paint | **Midnight Foundry:** satin charcoal body, aged copper edge trim, and frost along the seams. | **Winter Oak:** muted timber-brown accents over deep navy, a subtle oak-grain decal on one panel. |
| Camp theme | **First Watch:** smoked-oak trim and amber lantern housings, with the baseline camp silhouette preserved. | **Northlight:** blue-stained timber and brushed nickel trim, with frost and cool lantern glass. |

World 1 discovery options (choose one, no reward or progression gate):
1. **Hearth plaque:** “To every survivor who turns snow into shelter: welcome home.”
2. **Camp guestbook:** “You kept the first light burning. Pass it on.”
3. **Trail marker:** “If you made it this far, leave the next traveler a light.”

## UI copy and QA

- Public chip: **Creator**. Use accompanying text, not color alone. Hide exclusive categories from public purchase surfaces; for the designated owner, use **Creator signature · Cosmetic only**. For an entitled Game Master SKU, use **Claim at no cost**; never present a billing sheet, provider receipt, or spend confirmation.
- Verify the two authorized Game Masters' ordinary perks separately from one designated Creator, across fresh sessions, account switching, session refresh, reinstall, revocation, stale designation and ordinary max VIP. Confirm full restoration only from trusted state, and no signature mint on store, transfer or local restore routes.
- Test visible and announced title on profiles and in shared moments, safe areas and larger text; check payload allowlists and support-log redaction without real account identifiers. Verify chosen Easter egg in World 1, separate from campaign objectives and reward balances.
- Verify the largest public free-finish window is inherited without bypassing level gates, admin step-up/audit, dual grant retries, scope, and separation from normal economy, revenue, and leaderboard/zero-dollar results. Those are not proven by the local Creator fixture.
- Handoff: Forge owns private binding, authenticated projection and transactional entitlement/billing boundary; A owns app/profile/shared card composition; Loom owns final PBR art; Warden owns independent review at the established threshold. Keep disabled until matching server, UI, accessibility and test evidence exists.

The accompanying offline test models a trusted fixture server decision; it is not evidence of auth, cache invalidation, idempotent live grants, moderation or device rendering.

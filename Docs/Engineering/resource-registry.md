# Resource-kind registry (M1 step 1)

Owner: Forge. Audience: Anvil (raid and settlement code), Compass (economy spec).
Branch: `alfred/t12-m1-levels-2026-12-01`. Save format: **v17, unchanged**.

`HavenlineLevel1/field_resource_kinds.gd` is the one place that says which
resource kinds exist and what each one is. Before this change the same facts were
copied into about ten lists (inventory, settlement, logistics, storage house,
goods pack, truck art, `price_text`). Those lists are now aliases of constants
that live in the registry, so behaviour is identical: same kinds, prices,
storage, lanes and save bytes.

## What is in it

`DEFS` maps a kind id to its attributes. Unset fields take `DEFAULTS`.

| field | meaning |
|---|---|
| `order` | unique position in the global kind order. Every derived list iterates in this order. |
| `label` | display title (`Inventory.TITLES`). |
| `category` | `raw`, `mineral`, `fuel`, `product` or `currency`. |
| `form` | storage form. `bundle`: shown as bundles x `Progress.UNITS_PER_BUNDLE` (wood, stone, meat, minerals). `piece`: whole pieces (planks, blocks, meal, money). `unit`: whole drums or litres (crude_oil, fuel). |
| `status` | `live` or `planned`. Planned kinds are inert: in no live list, no slot, lane or bay. |
| `epoch` | save-history tag for inventory slots: 0 original wood/stone/meat, 1 minerals (pre-salvage), 2 fuel (pre-oil), 3 crude_oil, 4 planned. Drives `PRE_SALVAGE_KINDS`, `PRE_OIL_KINDS`, `ORIGINAL_KINDS` used by `Inventory.restore()` migrations. |
| `in_inventory` | has a slot in `Inventory.carried/stored/...` (`Inventory.KINDS`, `EMPTY`, `TITLES`, `WORKER_LOAD`). |
| `carryable` | can sit in the player pack. |
| `truck_cargo` / `truck_load_order` | counted in `Settlement.CARGO_KINDS`, and the draw order of `SnowTruckArt.LOAD_KINDS`. |
| `bay`, `bay_label` | storehouse bay and balance label positions (`StorageHouse.BAYS/LABELS`). |
| `pack_bay_x` | x of the processed-goods bay (`GoodsPack.BAYS`). |
| `lane`, `extra_lanes` | conveyor lane ids (`Logistics.LANES/TRANSIT/CLOCK`). `meal` also owns `stored_meal` and `meal_to_store`. |
| `planned_lane` | lane the kind will get once it has a producer. Not live. |
| `inputs` | `{kind: count}` recipe. 1:1 conversions drive `Logistics.PRODUCT` and `INPUT_FOR`. |
| `cycle_seconds` | raw kinds with a worker station (`Settlement.CYCLE_SECONDS`, `KINDS`, hoppers). |
| `hand_product` | hand-crafted at the garage (`Settlement.HAND_PRODUCTS`, `Inventory.GARAGE_CREDIT_INPUT`). `meal` is deliberately not one. |
| `rack_space` | product shelf capacity (`Logistics.STORE/SPACE`). |
| `price_order`, `price_word` | position and word in `Progress.price_text` (pieces print raw, others x10). |

Registered kinds today: wood, stone, meat, coal, slate, metal, fuel, crude_oil,
planks, blocks, meal, money, plus the planned **steel** (2 metal + 1 coal at a smelter, T85 TBD-F19)
and **frame** (1 steel + 2 planks + 1 blocks). Steel and frame come from Compass
T85 (`compass/t85-economy-2026-11-30` @75c1089e). Their `form` (steel bundle, frame piece) is provisional until Compass and Loom confirm it. They have ids and recipes only:
no producer, slot, lane, bay or price. Fuel's input (1 crude_oil per fuel,
`Depot.advance_refinery`) is recorded but not used to derive any live list.

## Derived constants (why they are literals)

GDScript cannot call a function in a `const` initializer, and the old lists are
consts that other consts embed (`Settlement.EMPTY`, `Inventory.EMPTY`). So the
registry carries the derived lists as literal constants in a `DERIVED` block, and
`Registry.validate()` rebuilds each one from `DEFS` and fails on any difference.
`test_resource_registry.gd` runs `validate()` and also compares every consumer
constant to a frozen copy of the pre-refactor list. Dictionary key order is kept
(`validate()` skips it only for BAYS, LABELS, TRANSIT, CLOCK, whose old order
differed from the global one).

## How to add a kind

1. Add an entry to `DEFS` with a fresh `order`. Give it a `label`, `category`, `form`.
2. Set only the attributes it needs. A kind that only exists in recipes stays `planned`.
3. Run `Registry.derived_source()` (for example from a one-line `--script`) and
   paste its output over the `DERIVED` block. Keep the old key order for BAYS,
   LABELS, TRANSIT, CLOCK if you must not change them.
4. `validate()` must return no problems. Add the new id to `test_resource_registry.gd`
   (the frozen `OLD_*` lists stay as they are; the test then asserts the new kind is
   in exactly the lists you intended).
5. A kind that gets an inventory slot (`in_inventory`, epoch <= 3 or a new epoch)
   changes `Inventory.EMPTY` and so the save shape: that needs a save-version bump
   and a migration, see below. Do not flip `in_inventory` without it.
6. Art, audio and HUD still need their own assets (see "Not migrated").

## How saves reference kind ids

Kind ids are the dictionary keys in the save, as plain strings:

- `carried`, `stored`, `paid.<offer>`, `worker_load`, and `collected` values
  (`collected[token] = kind`) in the inventory state.
- `settlement.hoppers`, `work_seconds`, `line_load`, `line_progress`, `counter_stock`,
  `product_store`, `hand_products`, and the market and truck quote tables.
- Lane ids (`wood ... stored_meal, meal_to_store`) key `line_load` and `line_progress`.

Consequences: never rename or reuse an id. Adding a kind that is not in
`Inventory.EMPTY` writes nothing, so planned kinds are save-neutral. When a slot is
added, `Inventory.restore()` picks the key set from the version and the `epoch`
lists (`PRE_OIL_KINDS`, `PRE_SALVAGE_KINDS`, `ORIGINAL_KINDS`) and zero-fills new
keys. A new epoch needs a new list there.

## Save version plan

- **v17** (now): unchanged. This refactor writes and reads identical bytes.
- **v18** (Forge, reserved): the next save-shape change Forge makes in M1. The most
  likely content is giving steel and frame inventory slots once a producer lands:
  epoch 4, zero-filled `steel` and `frame` in carried/stored/WORKER_LOAD on restore
  from v17. Until then nothing uses 18.
- **v19** (Anvil): `settlement.equipment_level` (int, default 1) and
  `settlement.post_l50_seconds` (float, default 0.0). These are plain settlement
  keys, not kinds. Restore from v18 or older fills the defaults. Take the number
  after v18 lands so the two bumps do not collide.

If Anvil needs v19 before v18 exists, take v18 and tell Forge; the registry does
not care which feature owns which number.

## Not migrated (still literal on purpose)

These mention kinds but are presentation or per-asset data, left alone in step 1:
`field_carry.gd` (BAY_X, tier_height, the crude_oil/fuel checks), `field_stock_layout.gd`,
`field_goods_exchange.gd` positions, `mining_resources.gd` KINDS, `field_harvest_yields`
DEPOSITS, `field_audio` ORE_PITCH, `world_landscape` DISTRICT_MINERALS, `field_art`
WIDTHS, `field_hud` icons, and the Label3D bay-name list in `field_storage_house.gd`.
A new kind needs entries there before it can be seen or heard.

## Recipe API

The registry stores `inputs` as data only. There is no crafting or recipe API yet.
Anything that consumes `inputs` should go through the registry so that recipe
changes stay in one file.

## Known gaps

- Fuel's 1:1 crude-to-fuel ratio is in code (`Depot.advance_refinery`); T85 marks the
  design ratio TBD-F18, so it is recorded here but unchanged.
- `Playtests/T10-Feedback/Runtime-Source/script-manifest.json` lists scripts of the
  legacy 0.10.7 APK used by `prepare_runtime.py`. The new script is not in that
  manifest, because that tool only re-compiles scripts already shipped in that APK.

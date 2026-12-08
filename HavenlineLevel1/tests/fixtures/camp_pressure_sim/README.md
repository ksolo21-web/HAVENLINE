The camp-pressure smoke test drives the shipping scheduler from the old Compass
coverage fixture. The launch target geometry is pending the landing of #166.
The engine takes site positions, outward normals, tower positions, the axe count,
and a terrain predicate as inputs. It runs at 20 ms. The 0.72 tower availability
factor applies only to this simulation.

The older `l50_raid_sim` fixtures describe the archived multi-tower ticket
prototype. They remain available for reproducing #169's results. Their existing
CI status is preserved until the authored-layout harness replaces that coverage.

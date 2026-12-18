import json
import tempfile
import unittest
from simulate import (DATA, Run, Blocked, bank, can_exit, expand, offline, repair,
                      simulate, tower, write, Path)


class Simulation(unittest.TestCase):
    def setUp(self):
        self.d=json.loads((DATA/'world1_l11_l50.json').read_text())
        self.l=self.d['levels'][0]
        self.rules=self.d['rules']
        self.run=Run(self.d,'typical',1)

    def test_recipe_chain(self):
        raw,seconds=expand({'frame':2},self.rules['recipes'])
        self.assertEqual(raw,dict(wood=4,stone=2,metal=4,coal=2))
        self.assertEqual(seconds,29)
        with self.assertRaises(Blocked):
            expand({'frame':1},self.rules['recipes'],{'smelter'})

    def test_bill_and_exit(self):
        r=self.run.play(self.l)
        self.assertEqual(r['paid'],[x['id'] for x in self.l['items']])
        self.assertTrue(r['exit'])
        self.assertFalse(can_exit(self.l,r['paid'][:-1],r['served'],'W1-L10'))
        self.assertFalse(can_exit(self.l,r['paid'],0,'W1-L10'))

    def test_offline(self):
        cfg=self.rules['offline_production']
        self.assertEqual(offline(900,cfg,set()),(240,420))
        self.assertEqual(offline(900,cfg,{'storehouse_upgrade'}),(360,180))
        self.assertEqual(offline(-20,cfg,set()),(0,0))

    def test_daily_bank(self):
        cfg=self.rules['daily_goals']
        self.assertEqual(bank(0,cfg),3)
        self.assertEqual(bank(8,cfg),9)

    def test_repair(self):
        self.assertEqual(repair({'wood':9,'stone':18},10,30,.35),dict(wood=2,stone=3))

    def test_clock(self):
        self.run.gap=300
        first=self.run.play(self.l)
        self.assertGreater(first['raids'],0)
        self.assertEqual(self.run.gap,first['raid_remaining_s'])
        second=self.run.play(self.d['levels'][1])
        self.assertEqual(second['raids'],second['repelled']+second['failed'])

    def test_tower(self):
        self.assertAlmostEqual(tower(1),.6*3/1.65)
        self.assertGreater(tower(5),tower(1))

    def test_personas(self):
        for persona,plan in self.d['personas'].items():
            run=Run(self.d,persona,1)
            result=run.play(self.l)
            self.assertGreaterEqual(result['sessions'],1)
            self.assertEqual(result['daily_min']>0,plan['dailies'][0]>0)

    def test_determinism(self):
        with tempfile.TemporaryDirectory() as tmp:
            for folder in ['a','b']:
                write(simulate(self.d,['casual'],42,12,15),Path(tmp)/folder)
            for f in (Path(tmp)/'a').iterdir():
                self.assertEqual(f.read_bytes(),(Path(tmp)/'b'/f.name).read_bytes())

    def test_dead_end(self):
        self.rules['recipes']['fuel']['inputs']={'missing':1}
        with tempfile.TemporaryDirectory() as tmp:
            f=Path(tmp)/'broken.json'
            f.write_text(json.dumps(self.d))
            r=simulate(json.loads(f.read_text()),['typical'],1)['levels'][0]
            self.assertFalse(r['exit'])
            self.assertEqual(r['flags'][0]['actual'],'missing')

    def test_duplicate(self):
        self.l['items'][1]['id']=self.l['items'][0]['id']
        with self.assertRaisesRegex(ValueError,'duplicate'):
            self.run.play(self.l)

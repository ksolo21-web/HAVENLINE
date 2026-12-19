import unittest
from run import PANELS, issues, contrast, overlaps


def button(name='Close',rect=(100,200,140,140)):
    return dict(control=name,text=name,need=(50,20),space=(130,120),interactive=True,
                fg='ffffff',bg='000000',px=20,rect=rect,scroll=False)


def rules(*controls,screen='flip7_cover'):
    return list(issues(dict(panel='test',screen=screen,controls=controls)))


class Geometry(unittest.TestCase):
    def test_bounds(self):
        clipped=button()
        clipped['space']=(40,20)
        self.assertEqual(rules(clipped)[0][2],'text bounds')

    def test_overlap(self):
        self.assertFalse(overlaps([0,0,10,10],[10,0,10,10]))
        self.assertEqual(rules(button(),button('other'))[0][2],'overlap')

    def test_scroll_clip(self):
        scroll=dict(control='a',rect=[100,200,140,140],reach=500,end=500,
                    scroll=False,interactive=False)
        off=button('a/off',(-200,200,140,140))
        off['scroll']=True
        self.assertFalse(rules(scroll,off,button()))
        scroll['end']=450
        self.assertEqual(rules(scroll,off,button())[0][2],'scroll end')

    def test_density(self):
        for dp,severity in [(47,'error'),(48,'warning'),(52,None)]:
            result=rules(button(rect=(100,200,140,dp*342/160)))
            self.assertEqual(result[0][0] if result else None,severity)

    def test_edges(self):
        self.assertEqual(rules(button(rect=(-1,200,140,140)))[0][2],'safe area')
        result=rules(button(rect=(480,84,160,160)),screen='fold7_cover_bars')
        self.assertEqual(result[0][2],'reserved')
        self.assertEqual(rules(button('Open'))[-1][2],'exit')

    def test_contrast(self):
        self.assertEqual(contrast('000000','ffffff'),21)
        self.assertEqual(contrast('222222','222222'),1)

    def test_registry(self):
        self.assertEqual(len(PANELS),len({p['name'] for p in PANELS}))
        self.assertEqual({p['page'] for p in PANELS if p['kind']=='missions'},set(range(8)))
        for p in PANELS:
            self.assertIn(dict(missions='page',reward='level',dock='tab')[p['kind']],p)

    def test_repeat(self):
        self.assertEqual(rules(button(),button('2')),rules(button(),button('2')))

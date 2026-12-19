import unittest
try:
    from drill import Field,Pilot,episode
except ImportError:
    Field=None

@unittest.skipUnless(Field,'requires scipy and opencv')
class TestDrill(unittest.TestCase):
    def test_pixels(self):
        f=Field(0)
        f.units=[[390,155,-5,0]]
        self.assertEqual(Pilot().act(f.frame()),1)
    def test_hit(self):
        f=Field(0)
        f.units[4]=[298,155,4,0]
        f.step(0)
        self.assertEqual(f.hits,1)
    def test_collect(self):
        f=Field(0)
        f.units[0]=[298,155,4,0]
        f.step(0)
        self.assertEqual(f.cs,1)
    def test_reproducible(self):
        self.assertEqual(episode(91,True,30)[0],episode(91,True,30)[0])

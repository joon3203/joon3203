"""Browser integration. Run with CHROME_BIN set for a preinstalled Chromium."""
import os,unittest
try:
    from arena_driver import sync_playwright,connect,tick,ARENA
except ImportError:
    sync_playwright=None

@unittest.skipUnless(sync_playwright and os.environ.get('NEXUS_BROWSER_TEST'),'opt in with NEXUS_BROWSER_TEST=1')
class InputTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.pw=sync_playwright().start()
        cls.browser=cls.pw.chromium.launch(executable_path=os.environ.get('CHROME_BIN'),args=['--disable-gpu'])
    @classmethod
    def tearDownClass(cls):
        cls.browser.close()
        cls.pw.stop()
    def test_browser_inputs(self):
        p=connect(self.browser)
        for i in range(110): tick(p)
        stats=p.evaluate('stats')
        print('Browser inputs',stats)
        self.assertEqual(stats['trusted'],stats['mouse']+stats['Q']+stats['E'])
        for k in ['moves','damage','attacks','acceptedQ','acceptedE','dodged']:
            self.assertGreater(stats[k],0,k)
        p.click('#pause')
        state=p.evaluate('driver.summary()')
        tick(p)
        self.assertEqual(state,p.evaluate('driver.summary()'))
        p.close()
    def test_autoplay(self):
        p=self.browser.new_page()
        p.goto(ARENA.split('#')[0])
        p.wait_for_timeout(650)
        self.assertGreater(p.evaluate('stats.moves'),0)
        p.click('#manual')
        prev=p.evaluate('stats.mouse')
        p.wait_for_timeout(350)
        self.assertEqual(prev,p.evaluate('stats.mouse'))
        p.locator('canvas').click(button='right',position={'x':230,'y':180})
        self.assertEqual(prev+1,p.evaluate('stats.mouse'))
        p.click('#manual')
        p.click('#reset')
        self.assertEqual(p.evaluate('seed'),2)
        p.close()
    def test_blank_pixels(self):
        p=connect(self.browser)
        self.assertTrue(p.evaluate('decide(new ImageData(1000,420))===null'))
        p.close()

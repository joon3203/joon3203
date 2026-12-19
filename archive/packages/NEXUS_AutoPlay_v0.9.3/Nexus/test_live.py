import unittest,threading,http.client,json
try:
    import live
except ImportError:
    live=None

@unittest.skipUnless(live,'optional OpenCV and scipy')
class LiveTests(unittest.TestCase):
    def setUp(self):
        self.s=live.serve()
        self.worker=threading.Thread(target=self.s.serve_forever,args=(.02,),daemon=True)
        self.worker.start()
        img=live.np.zeros((540,960,3),live.np.uint8)
        img[190:196,240:300]=(10,12,246)
        self.data=live.cv2.imencode('.jpg',img)[1].tobytes()
    def tearDown(self):
        self.s.shutdown()
        self.worker.join()
        self.s.server_close()
    def call(self,body=None,session='1',**headers):
        conn=http.client.HTTPConnection(self.s.host,timeout=5)
        h={'Origin':self.s.origin,'Content-Type':'image/jpeg','X-Nexus-Session':session}
        h.update(headers)
        conn.request('POST',self.s.entry+'frame',self.data if body is None else body,h)
        r=conn.getresponse()
        data=r.read()
        conn.close()
        return r.status,data
    def test_origin(self):
        self.assertEqual(self.call(Origin='https://example.org')[0],403)
        self.assertEqual(self.call(Host='example.org')[0],403)
    def test_bad_jpeg(self):
        self.assertEqual(self.call(b'not a jpeg')[0],400)
    def test_reset(self):
        for session,age in [('1',1),('1',2),('2',1)]:
            status,raw=self.call(session=session)
            self.assertEqual(status,200)
            obj=json.loads(raw)[0]
            self.assertEqual(obj['color'],'red')
            self.assertEqual(obj['age'],age)

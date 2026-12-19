"""Protocol integration test: no Expo simulator or device is required."""
import asyncio
import sys
from pathlib import Path
from aiohttp import web, ClientSession, WSServerHandshakeError

SERVER = Path(__file__).resolve().parents[1] / 'server'
sys.path.insert(0, str(SERVER))
from server import make_app

async def expect(ws, kind, timeout=3):
    for _ in range(16):
        msg = await asyncio.wait_for(ws.receive_json(), timeout)
        if msg.get('type') == kind:
            return msg
    raise AssertionError(f'Expected {kind} in first 16 messages')

async def run():
    app = make_app()
    runner = web.AppRunner(app, access_log=None)
    await runner.setup()
    site = web.TCPSite(runner, '127.0.0.1', 0)
    await site.start()
    port = site._server.sockets[0].getsockname()[1]
    url = f'http://127.0.0.1:{port}/ws'
    async with ClientSession() as client:
        for mode in ['friend', 'date', 'random', 'connect']:
            a = await client.ws_connect(url, origin=f'http://127.0.0.1:{port}')
            b = await client.ws_connect(url, origin=f'http://127.0.0.1:{port}')
            await expect(a, 'hello');await expect(b, 'hello')
            search_a={'type':'search','mode':mode,'name':'휴대폰','interests':['개발'],'adultConfirmed':mode=='date'}
            search_b={'type':'search','mode':mode,'name':'웹브라우저','interests':['개발'],'adultConfirmed':mode=='date'}
            if mode=='date':
                await a.send_json(dict(search_a, adultConfirmed=False))
                await expect(a, 'error')
            await a.send_json(search_a)
            await expect(a,'searching')
            await b.send_json(search_b)
            paired_a=await expect(a,'paired')
            paired_b=await expect(b,'paired')
            assert paired_a['matchId']==paired_b['matchId']
            assert paired_a['initiator']!=paired_b['initiator']
            assert paired_a['partner']['name']=='웹브라우저'
            await a.send_json({'type':'chat','message':'안녕하세요'})
            assert (await expect(b,'chat'))['message']=='안녕하세요'
            await a.send_json({'type':'audio-ready'})
            await expect(a,'audio-status')
            await b.send_json({'type':'audio-ready'})
            assert (await expect(a,'audio-status'))['peer']
            assert (await expect(b,'audio-status'))['peer']
            await a.send_json({'type':'camera-intent','enabled':True})
            await expect(a,'camera-status');await expect(b,'camera-status')
            await b.send_json({'type':'camera-intent','enabled':True})
            assert (await expect(a,'camera-status'))['peer']
            assert (await expect(b,'camera-status'))['peer']
            await a.send_json({'type':'signal','signal':{'kind':'candidate','candidate':{'candidate':'test'}}})
            assert (await expect(b,'signal'))['signal']['kind']=='candidate'
            await a.send_json({'type':'friend-request'})
            await expect(a,'friend-pending');await expect(b,'friend-requested')
            await b.send_json({'type':'friend-request'})
            await expect(b,'friend-pending');await expect(a,'friend-requested')
            await expect(a,'friend-match');await expect(b,'friend-match')
            if mode=='friend':
                await a.send_json({'type':'report','reason':'spam'})
                await expect(a,'reported');await expect(b,'peer-left')
            elif mode=='date':
                await a.send_json({'type':'block'})
                await expect(a,'blocked');await expect(b,'peer-left')
            else:
                await a.send_json({'type':'cancel'})
                await expect(a,'idle');await expect(b,'peer-left')
            await a.close();await b.close()
            print(f'PASS {mode}: pair, chat, media consent, signal, friend, end')
        # Browser-origin restriction must still be enforced.
        try:
            await client.ws_connect(url, origin='https://untrusted.example')
            raise AssertionError('Cross-origin WebSocket was accepted')
        except WSServerHandshakeError as e:
            assert e.status==403
        print('PASS browser WebSocket origin isolation')
    await runner.cleanup()

if __name__=='__main__':
    asyncio.run(run())

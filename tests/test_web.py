#!/usr/bin/env python3
"""Exercise the actual WebAssembly game in Chromium under a Pages-style path."""

import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import shutil
import tempfile
from threading import Thread

from playwright.sync_api import expect, sync_playwright

XR_FIXTURE = """
(() => {
  const identity = [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1];
  const proj = [1.4,0,0,0, 0,1.4,0,0, 0,0,-1.001,-1, 0,0,-.16,0];
  const transform = {position:{x:0,y:0,z:0}, orientation:{x:0,y:0,z:0,w:1}};
  class Session extends EventTarget {
    inputSources = [];
    updateRenderState(state) { this.renderState = state; }
    async requestReferenceSpace() { return {}; }
    requestAnimationFrame(callback) {
      return requestAnimationFrame((time) => {
        if (this.closed) return;
        callback(time, {getViewerPose: () => ({transform, views:[0,1].map((index) =>
          ({index, transform:{inverse:{matrix:identity}}, projectionMatrix:proj}))})});
      });
    }
    async end() { this.closed = true; this.dispatchEvent(new Event('end')); }
  }
  Object.defineProperty(navigator,'xr',{value:{isSessionSupported:async () => true,
    requestSession:async () => new Session()}});
  WebGL2RenderingContext.prototype.makeXRCompatible = async function() {};
  window.XRWebGLLayer = class {
    constructor(_, gl) {
      this.framebuffer = gl.createFramebuffer();
      gl.bindFramebuffer(gl.FRAMEBUFFER,this.framebuffer);
      const target = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D,target);
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,640,360,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
      gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,target,0);
      gl.bindFramebuffer(gl.FRAMEBUFFER,null);
    }
    getViewport(view) { return {x:view.index*320,y:0,width:320,height:360}; }
  };
})();
"""


class QuietServer(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def start(page, url, errors):
    page.on('pageerror', lambda error: errors.append(str(error)))
    page.on('console', lambda message: errors.append(message.text)
            if 'Runtime error' in message.text or 'Boot error' in message.text else None)
    page.goto(url, wait_until='domcontentloaded')
    page.get_by_role('button', name='Begin journey').click(timeout=30000)
    expect(page.locator('#entrance')).to_be_hidden()
    page.wait_for_function("() => !!document.querySelector('canvas').getContext('webgl2')")


def test(browser, url, screenshots):
    errors = []
    desktop = browser.new_page(viewport={'width': 1360, 'height': 850})
    desktop.add_init_script(XR_FIXTURE)
    start(desktop, url, errors)
    expect(desktop.locator('#touch')).to_be_hidden()
    desktop.wait_for_function("""() => new Promise(resolve => {
      const request = indexedDB.open('/games/massive/saves');
      request.onerror = () => resolve(false);
      request.onsuccess = () => {
        const db = request.result;
        const transaction = db.transaction('FILE_DATA');
        const keys = transaction.objectStore('FILE_DATA').getAllKeys();
        keys.onsuccess = () => { resolve(keys.result.some(k => k.endsWith('massive-a.engb'))); db.close(); };
        keys.onerror = () => { resolve(false); db.close(); };
      };
    })""")
    desktop.evaluate("""() => {
      window.xrFrames = 0;
      const submit = Module._eng_web_submit_xr_frame;
      Module._eng_web_submit_xr_frame = (...args) => { submit(...args); window.xrFrames++; };
    }""")
    desktop.get_by_role('button', name='Enter VR').click()
    desktop.wait_for_function('window.xrFrames >= 3')
    desktop.get_by_role('button', name='Exit VR').click()
    expect(desktop.get_by_role('button', name='Enter VR')).to_be_visible()
    if screenshots:
        desktop.screenshot(path=screenshots / 'desktop.png')
    desktop.reload()
    expect(desktop.get_by_role('button', name='Continue journey')).to_be_enabled(timeout=30000)
    desktop.close()

    phone = browser.new_page(viewport={'width': 390, 'height': 844}, is_mobile=True, has_touch=True)
    start(phone, url, errors)
    expect(phone.locator('#touch')).to_be_visible()
    for name in ('Sword', 'Spell', 'Dodge', 'Use'):
        expect(phone.get_by_role('button', name=name, exact=True)).to_be_visible()
    phone.evaluate("""() => {
      window.motion = [];
      const move = Module._eng_web_set_touch_stick;
      Module._eng_web_set_touch_stick = (x,y) => { window.motion.push([x,y]); move(x,y); };
    }""")
    stick = phone.locator('#move-stick').bounding_box()
    cdp = phone.context.new_cdp_session(phone)
    x, y = stick['x'] + stick['width'] / 2, stick['y'] + stick['height'] / 2
    cdp.send('Input.dispatchTouchEvent', {'type':'touchStart','touchPoints':[{'x':x,'y':y}]})
    cdp.send('Input.dispatchTouchEvent', {'type':'touchMove','touchPoints':[{'x':x+20,'y':y-20}]})
    phone.wait_for_function('window.motion.some(([x,y]) => x > 0.1 && y > 0.1)')
    cdp.send('Input.dispatchTouchEvent', {'type':'touchEnd','touchPoints':[]})
    phone.wait_for_function('window.motion.at(-1).every(v => v === 0)')
    phone.get_by_role('button', name='Spell').tap()
    if screenshots:
        phone.screenshot(path=screenshots / 'phone.png')
    phone.close()
    assert not errors, errors
    print('Chromium WebGL2, simulated XR stereo and return, mobile touch, and IndexedDB restore passed')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('bundle', type=Path)
    parser.add_argument('--chromium')
    parser.add_argument('--screenshots', type=Path)
    args = parser.parse_args()
    if args.screenshots:
        args.screenshots.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='massive-web-') as tmp:
        (Path(tmp) / 'massive').symlink_to(args.bundle.resolve(), target_is_directory=True)
        handler = partial(QuietServer, directory=tmp)
        with ThreadingHTTPServer(('127.0.0.1', 0), handler) as server:
            thread = Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                with sync_playwright() as pw:
                    browser = pw.chromium.launch(executable_path=args.chromium or shutil.which('chromium'),
                        args=['--enable-unsafe-swiftshader', '--use-angle=swiftshader'])
                    test(browser, f'http://127.0.0.1:{server.server_port}/massive/?seed=42', args.screenshots)
                    browser.close()
            finally:
                server.shutdown()
                thread.join()


if __name__ == '__main__':
    main()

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
  window.xrTestPad = {buttons: Array.from({length:6}, () => ({value:0, pressed:false})), axes:[0,0,0,0]};
  class Session extends EventTarget {
    inputSources = [{handedness:'left', gripSpace:{}, gamepad:window.xrTestPad}];
    updateRenderState(state) { this.renderState = state; }
    async requestReferenceSpace() { return {}; }
    requestAnimationFrame(callback) {
      return requestAnimationFrame((time) => {
        if (this.closed) return;
        callback(time, {getPose: () => ({transform}), getViewerPose: () => ({transform, views:[0,1].map((index) =>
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

FOG_PROBE = """
(() => {
  const prototype = WebGL2RenderingContext.prototype;
  const upload = prototype.texSubImage2D;
  window.sightUpload = {unknown: false, visible: false, fading: false};
  prototype.texSubImage2D = function(...args) {
    if (args[4] === 32 && args[5] === 32 && args[6] === this.RG && ArrayBuffer.isView(args[8])) {
      const field = args[8], start = args[9] || 0;
      for (let i = start; i < start + 2048; i += 2) {
        window.sightUpload.visible ||= field[i+1] === 0;
        window.sightUpload.unknown ||= field[i+1] === 255;
        window.sightUpload.fading ||= field[i] !== field[i+1];
      }
    }
    return upload.apply(this, args);
  };
})();
"""

POINTER_FIXTURE = """
local start_game,step_game=init,update
local phase,ox,oz,foe=0
local walk_x,walk_z
local function signal(s) eng.log.info("MASSIVE_POINTER "..s) end
function init()
    start_game()
    local s=game.state
    ox,oz=s.hero.x,s.hero.z
    foe=s.world.enemies[1]
    foe.x,foe.z,foe.phase,foe.timer=ox+2.6,oz,"recover",900
    s.world.enemies={foe}
end
function update(dt)
    local s=game.state
    local before=s.clock
    step_game(dt)
    if eng.input.menu_state() then
        assert(s.clock==before,"Menu paused simulation")
        if not s.test_paused then signal("paused");s.test_paused=true end
        return
    end
    if phase==0 and s.test_paused then
        local x,y=eng.camera.project(ox-2.4,.04,oz+.5)
        signal(string.format("ground %.2f %.2f",x,y));phase=1
    elseif phase==1 and s.hero.order then
        assert(not s.hero.attack and not s.hero.order.target)
        walk_x,walk_z=s.hero.order.x,s.hero.order.z
        signal(string.format("walking %.2f %.2f",walk_x,walk_z));phase=2
    elseif phase==2 and not s.hero.order then
        local p=s.hero
        assert((p.x-ox)^2+(p.z-oz)^2>.5^2 and (p.x-walk_x)^2+(p.z-walk_z)^2<.45^2,
            string.format("Walk ended at %.2f %.2f for %.2f %.2f",p.x,p.z,walk_x,walk_z))
        local x,y=eng.camera.project(foe.x,1.127,foe.z)
        signal(string.format("enemy %.2f %.2f",x,y));phase=3
    elseif phase==3 and foe.hp<foe.def.hp then
        assert(s.hero.sword>0);signal("struck");phase=4
        foe.x,foe.z=ox+24,oz+24
    elseif phase==4 and s.world.map_open then phase=5
    elseif phase==5 and not s.world.map_open then
        local chest=s.world.chunks["0_0"].chests[1]
        local x,y=eng.camera.project(chest.x-s.world.base_x,.04,chest.z-s.world.base_z)
        signal(string.format("coffer %.2f %.2f",x,y));phase=6
    elseif phase==6 then
        local order=s.hero.order
        local chest=s.world.chunks["0_0"].chests[1]
        if s.world.bag.coins>0 or (order and not order.target and (order.x-chest.x)^2+(order.z-chest.z)^2<2) then
            signal("collecting");phase=7
        end
    elseif phase==7 and s.world.bag.coins>0 then
        signal("paid");phase=8
    end
end
"""

TOUCH_FIXTURE = """
local live_init, live_update = init, update
local target, taps, attacks, ready = nil, 0, 0, -1
local chunks=eng.mod.include("scripts/chunks.lua")
local campaign=eng.mod.include("scripts/campaign.lua")
local crossing,previous,hero
local function trace(message)
    eng.log.info("MASSIVE_MOBILE " .. message)
end

function init()
    live_init()
    local s = game.state
    trace(string.format("start %d %d",s.world.cx,s.world.cz))
    target = s.world.enemies[1]
    target.x, target.z = s.hero.x+2, s.hero.z
    target.phase, target.timer = "recover", 90
    s.world.enemies = {target}
    local signal = s.world.signal
    s.world.signal = function(kind, p, a)
        signal(kind,p,a)
        if a and p == s.hero then
            attacks = attacks + 1
            trace(string.format("attack %d %s %d",attacks,kind,a.hits))
        end
    end
end

function update(dt)
    local _, x = eng.input.attack_tap()
    local s=game.state
    if attacks==3 and not crossing and eng.input.pressed("interact") then
        local gate=chunks.gates(s.journey.seed,4,4).east
        hero=s.hero
        hero.x,hero.z=4.5*chunks.size-.5,4*chunks.size+chunks.meters(gate)
        crossing="loading"
    end
    live_update(dt)
    local p = game.state.hero
    if crossing=="loading" and #s.world.todo==0 then
        previous=s.world.chunks[chunks.key(4,4)]
        assert(previous and s.world.chunks[chunks.key(5,4)])
        crossing="ready"
        trace("frontier ready")
    elseif crossing=="ready" and s.world.cx==5 then
        assert(previous==s.world.chunks[previous.key] and p==hero)
        crossing="done"
        trace("checkpoint " .. campaign.encode(s.journey))
    end
    if x then
        taps = taps + 1
        trace(string.format("tap %d %s",taps,p.attack and p.attack.kind or (p.evade > 0 and "dodge" or "idle")))
    end
    if ready < 0 then
        local ex, ey = eng.camera.project(target.x,2.45*.46,target.z)
        local gx, gy = eng.camera.project(p.x-5,.04,p.z)
        trace(string.format("points %.2f %.2f %.2f %.2f",ex,ey,gx,gy))
    end
    if p.wait == 0 and ready ~= attacks then
        ready = attacks
        trace("ready " .. ready)
    end
end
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
    desktop = browser.new_page(viewport={'width': 1120, 'height': 700})
    desktop.add_init_script(XR_FIXTURE)
    desktop.add_init_script(FOG_PROBE)
    pointer = []
    desktop.on('console', lambda message: pointer.append(message.text.split('MASSIVE_POINTER ')[-1])
               if 'MASSIVE_POINTER ' in message.text else None)
    def add_pointer_fixture(route):
        response = route.fetch()
        route.fulfill(response=response, body=response.text() + '\n' + POINTER_FIXTURE)
    desktop.route('**/games/massive/scripts/main.lua', add_pointer_fixture)
    desktop.goto(url, wait_until='domcontentloaded')
    if screenshots:
        desktop.get_by_role('button', name='Begin journey').wait_for()
        desktop.evaluate('document.fonts.ready')
        desktop.screenshot(path=screenshots / 'title.png')
    desktop.get_by_role('button', name='Controls', exact=True).click()
    expect(desktop.get_by_role('dialog')).to_be_visible()
    desktop.keyboard.press('Escape')
    start(desktop, url, errors)
    def read_trace(prefix):
        for _ in range(1000):
            match = next((message for message in pointer if message.startswith(prefix)), None)
            if match: return match
            desktop.wait_for_timeout(100)
        raise AssertionError((prefix,pointer,errors))
    def field_point(prefix):
        _,x,y=read_trace(prefix).split()
        field=desktop.locator('#canvas').bounding_box()
        return field['x']+float(x),field['y']+float(y)
    expect(desktop.locator('#hud-vitals')).to_contain_text('Life 100/100')
    desktop.get_by_role('button', name='Game menu').click()
    read_trace('paused')
    desktop.get_by_role('button', name='Close field guide').click()
    desktop.mouse.click(*field_point('ground '))
    read_trace('walking')
    enemy_point=field_point('enemy ')
    desktop.mouse.move(*enemy_point)
    expect(desktop.locator('#hud-target')).to_contain_text('Greyroad Raider')
    desktop.mouse.click(*enemy_point)
    read_trace('struck')
    desktop.keyboard.press('m')
    expect(desktop.locator('#map-button')).to_have_attribute('aria-pressed','true')
    if screenshots: desktop.screenshot(path=screenshots / 'map.png')
    desktop.keyboard.press('m')
    expect(desktop.locator('#map-button')).to_have_attribute('aria-pressed','false')
    desktop.mouse.move(*field_point('coffer '))
    desktop.mouse.down()
    try:
        read_trace('collecting')
    finally:
        desktop.mouse.up()
    read_trace('paid')
    expect(desktop.locator('#hud-loot')).to_contain_text('crowns')
    desktop.wait_for_function('sightUpload.visible && sightUpload.unknown && sightUpload.fading')
    expect(desktop.locator('#touch')).to_be_hidden()
    desktop.get_by_role('button', name='Armory', exact=True).click()
    rack = desktop.get_by_role('dialog', name='Armory')
    expect(rack).to_be_visible()
    expect(rack.locator('#arm-number')).to_contain_text('of 5')
    expect(rack.locator('#arm-damage')).to_contain_text('damage')
    if screenshots: desktop.screenshot(path=screenshots / 'armory.png')
    rack.get_by_role('button', name='Ranged', exact=True).click()
    expect(rack.locator('#arm-name')).to_have_text("Shepherd's sling")
    rack.get_by_role('button', name='Equip', exact=True).click()
    expect(rack.locator('#arm-training')).to_contain_text('Equipped')
    rack.get_by_role('button', name='Close armory').click()
    expect(rack).to_be_hidden()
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
      const grimoire = Module.onGrimoire;
      Module.onGrimoire = (open, card) => {
        window.xrBook = {open: !!open, id: Number(card.split(String.fromCharCode(10))[1])};
        grimoire(open, card);
      };
      const submit = Module._eng_web_submit_xr_frame;
      Module._eng_web_submit_xr_frame = (...args) => { submit(...args); window.xrFrames++; };
    }""")
    desktop.get_by_role('button', name='Enter VR').click()
    desktop.wait_for_function('window.xrFrames >= 3')
    desktop.evaluate('xrTestPad.buttons[5].pressed = true')
    desktop.wait_for_function('window.xrBook?.open')
    first = desktop.evaluate('xrBook.id')
    desktop.evaluate('xrTestPad.buttons[5].pressed = false; xrTestPad.axes[2] = 1')
    desktop.wait_for_function('id => xrBook.id === id + 1', arg=first)
    expect(desktop.get_by_role('dialog', name='Grimoire')).to_be_hidden()
    desktop.evaluate('xrTestPad.axes[2] = 0; xrTestPad.buttons[5].pressed = true')
    desktop.wait_for_function('!xrBook.open')
    desktop.evaluate('xrTestPad.buttons[5].pressed = false')
    desktop.get_by_role('button', name='Exit VR').click()
    expect(desktop.get_by_role('button', name='Enter VR')).to_be_visible()
    if screenshots:
        desktop.screenshot(path=screenshots / 'desktop.png')
    desktop.reload()
    expect(desktop.get_by_role('button', name='Continue journey')).to_be_enabled(timeout=30000)
    desktop.get_by_role('button', name='Continue journey').click()
    expect(desktop.locator('#hud-loot')).to_contain_text('crowns', timeout=30000)
    desktop.keyboard.press('i')
    expect(rack.locator('#arm-name')).to_have_text("Shepherd's sling")
    expect(rack.locator('#arm-training')).to_contain_text('Equipped')
    desktop.keyboard.press('Escape')
    expect(rack).to_be_hidden()
    # The named trial uses natural loot and its own IndexedDB mount.
    desktop.unroute('**/games/massive/scripts/main.lua')
    trial = url.split('?')[0] + '?trial=last-furrow'
    desktop.goto(trial, wait_until='domcontentloaded')
    desktop.get_by_role('button', name='Begin journey').click(timeout=30000)
    desktop.locator('#canvas').focus()
    desktop.keyboard.down('d')
    try:
        expect(desktop.locator('#hud-loot')).to_contain_text('crowns', timeout=45000)
    finally:
        desktop.keyboard.up('d')
    desktop.get_by_role('button', name='Armory', exact=True).click()
    expect(rack.locator('#arm-name')).to_have_text('The Last Furrow')
    expect(rack.locator('#arm-grade')).to_contain_text('Mythic')
    rack.get_by_role('button', name='Equip', exact=True).click()
    expect(rack.locator('#arm-training')).to_contain_text('Equipped')
    if screenshots: desktop.screenshot(path=screenshots / 'last-furrow.png')
    desktop.goto(url, wait_until='domcontentloaded')
    desktop.get_by_role('button', name='Continue journey').click(timeout=30000)
    desktop.get_by_role('button', name='Armory', exact=True).click()
    expect(rack.locator('#arm-name')).to_have_text("Shepherd's sling")
    desktop.close()

    phone = browser.new_page(viewport={'width': 390, 'height': 844}, is_mobile=True, has_touch=True)
    def install_touch_fixture(route):
        response = route.fetch()
        route.fulfill(response=response, body=response.text() + '\n' + TOUCH_FIXTURE)
    phone.route('**/games/massive/scripts/main.lua', install_touch_fixture)
    phone.add_init_script("""(() => {
      window.mobileTrace = [];
      const warn = console.warn;
      console.warn = (...args) => {
        const trace = String(args[0]).split('MASSIVE_MOBILE ')[1];
        if (trace) window.mobileTrace.push(trace);
        warn.apply(console, args);
      };
    })();""")
    start(phone, url, errors)
    expect(phone.locator('#touch')).to_be_visible()
    expect(phone.get_by_role('group', name='Aim joystick')).to_have_count(0)
    for name in ('Attack with Pitchfork', 'Cast Rushlight', 'Dodge', 'Use'):
        expect(phone.get_by_role('button', name=name, exact=True)).to_be_visible()
    phone.get_by_role('button', name='Armory', exact=True).tap()
    mobile_rack = phone.get_by_role('dialog', name='Armory')
    mobile_rack.get_by_role('button', name='Axes & bludgeons').tap()
    mobile_rack.get_by_role('button', name='Equip', exact=True).tap()
    expect(mobile_rack.locator('#arm-training')).to_contain_text('Equipped')
    mobile_rack.get_by_role('button', name='Close armory').tap()
    sword = phone.get_by_role('button', name='Attack with Cudgel', exact=True)
    spell = phone.get_by_role('button', name='Cast Rushlight', exact=True)
    hint = phone.locator('#attack-hint')
    expect(sword).to_have_attribute('aria-pressed', 'true')
    expect(hint).to_have_text('Tap an enemy')

    def wait_mobile(line):
        phone.wait_for_function('line => window.mobileTrace.includes(line)', arg=line)

    wait_mobile('ready 0')
    map_button=phone.get_by_role('button',name='Map',exact=True)
    map_button.tap();expect(map_button).to_have_attribute('aria-pressed','true')
    map_button.tap();expect(map_button).to_have_attribute('aria-pressed','false')
    points = phone.evaluate("window.mobileTrace.find(line => line.startsWith('points '))")
    ex, ey, gx, gy = map(float, points.split()[1:])
    field = phone.locator('#canvas').bounding_box()
    fx, fy = field['x'], field['y']
    phone.touchscreen.tap(fx + .82 * field['width'], fy + .78 * field['height'])
    wait_mobile('tap 1 idle')
    phone.touchscreen.tap(fx + ex, fy + ey)
    wait_mobile('attack 1 sword 1')
    wait_mobile('ready 1')

    spell.tap()
    expect(spell).to_have_attribute('aria-pressed', 'true')
    expect(hint).to_have_text('Tap an enemy or the ground')
    phone.touchscreen.tap(fx + gx, fy + gy)
    expect(hint).to_have_text('Tap an enemy')
    wait_mobile('attack 2 spell 0')
    wait_mobile('ready 2')
    phone.touchscreen.tap(fx + gx, fy + gy)
    wait_mobile('tap 4 idle')
    phone.touchscreen.tap(fx + ex, fy + ey)
    wait_mobile('attack 3 spell 1')
    phone.get_by_role('button', name='Use', exact=True).tap()
    wait_mobile('frontier ready')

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
    phone.wait_for_function("window.mobileTrace.some(line => line.startsWith('checkpoint '))")
    cdp.send('Input.dispatchTouchEvent', {'type':'touchEnd','touchPoints':[]})
    phone.wait_for_function('window.motion.at(-1).every(v => v === 0)')
    if screenshots:
        phone.screenshot(path=screenshots / 'phone.png')
    phone.wait_for_function("""() => new Promise(resolve => {
      const payload = window.mobileTrace.find(line => line.startsWith('checkpoint ')).slice(11);
      const request = indexedDB.open('/games/massive/saves');
      request.onsuccess = () => {
        const db = request.result;
        const files = db.transaction('FILE_DATA').objectStore('FILE_DATA').getAll();
        files.onsuccess = () => {
          resolve(files.result.some(file => file.contents && new TextDecoder().decode(file.contents).includes(payload)));
          db.close();
        };
      };
    })""")
    phone.reload()
    phone.get_by_role('button', name='Continue journey').tap(timeout=30000)
    wait_mobile('start 5 4')
    phone.close()
    assert not errors, errors
    print('Chromium WebGL2, mouse orders, animated fog, coffer weapon, equipment persistence, mobile armory, combat HUD, map, pause, simulated XR and mobile travel passed')


def test_library(browser, url, screenshots):
    errors = []
    page = browser.new_page(viewport={'width': 390, 'height': 844}, is_mobile=True, has_touch=True)
    trial = url.split('?')[0] + '?trial=grimoires'
    start(page, trial, errors)
    page.get_by_role('button', name='Grimoire', exact=True).tap()
    book = page.get_by_role('dialog', name='Grimoire')
    schools = book.locator('#book-school')
    chapters = book.locator('#book-chapters button')
    expect(schools.locator('option')).to_have_count(10)
    names = set()
    for i in range(10):
        schools.select_option(str(i))
        expect(chapters.first).to_have_attribute('data-id', str(i * 10 + 1))
        expect(book.locator('#book-level')).to_have_text('School 10/10')
        expect(chapters).to_have_count(10)
        expect(book.locator('#book-chapters [data-locked="false"]')).to_have_count(10)
        names.update(label[4:] for label in chapters.all_text_contents())
    assert len(names) == 100
    expect(chapters.last).to_contain_text('The Thirteenth Hour')
    schools.select_option('1')
    expect(chapters.last).to_contain_text('Ashfall Furnace')
    chapters.last.tap()
    expect(book.locator('#book-progress')).to_have_text('Mastery 10/10')
    expect(book.locator('#book-effect')).to_contain_text('Black embers')
    book.locator('#book-deep').tap()
    expect(book.locator('#book-deep')).to_have_attribute('aria-pressed', 'true')
    book.locator('#book-prepare').tap()
    expect(book.locator('#book-prepare')).to_have_text('Prepared')
    if screenshots: page.screenshot(path=screenshots / 'grimoire-phone.png')
    book.get_by_role('button', name='Close grimoire').tap()
    action = page.get_by_role('button', name='Cast Ashfall Furnace')
    expect(action).to_have_attribute('aria-pressed', 'true')
    action.tap()
    field = page.locator('#canvas').bounding_box()
    page.touchscreen.tap(field['x'] + field['width'] * .59, field['y'] + field['height'] * .45)
    page.wait_for_function("() => Number(/Focus (\\d+)/.exec(document.querySelector('#hud-vitals').textContent)?.[1]) < 68")
    page.reload()
    page.get_by_role('button', name='Continue journey').tap(timeout=30000)
    page.get_by_role('button', name='Grimoire', exact=True).tap()
    expect(book.locator('#book-spell')).to_have_text('Ashfall Furnace')
    expect(book.locator('#book-deep')).to_have_attribute('aria-pressed', 'true')
    expect(book.locator('#book-prepare')).to_be_disabled()
    start(page, url, errors)
    expect(page.locator('#hud-vitals')).to_contain_text('Spell mastery 1')
    page.get_by_role('button', name='Grimoire', exact=True).tap()
    expect(book.locator('#book-spell')).to_have_text('Rushlight')
    expect(book.locator('#book-progress')).to_contain_text('Mastery 1/10')
    expect(book.locator('#book-wide')).to_be_disabled()
    schools.select_option('1')
    expect(book.locator('#book-level')).to_have_text('Undiscovered')
    expect(book.locator('#book-prepare')).to_be_disabled()
    if screenshots:
        page.set_viewport_size({'width': 1360, 'height': 850})
        page.screenshot(path=screenshots / 'grimoire-desktop.png')
    page.close()
    assert not errors, errors
    print('All 100 library chapters, touch casting, mastery forms, persistence and isolated campaign saves passed')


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
                    url = f'http://127.0.0.1:{server.server_port}/massive/?seed=42'
                    test_library(browser, url, args.screenshots)
                    test(browser, url, args.screenshots)
                    browser.close()
            finally:
                server.shutdown()
                thread.join()


if __name__ == '__main__':
    main()

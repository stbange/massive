/* MIT. WebAssembly and WebXR bridge based on stbange/engine's public runner API. */
'use strict';

const el = (id) => document.getElementById(id);
const canvas = el('canvas');
const theater = el('theater');
const packagedGame = 'games/massive';
const furrowTrial = new URLSearchParams(location.search).get('trial') === 'last-furrow';
const libraryTrial = new URLSearchParams(location.search).get('trial') === 'grimoires';
const gameDirectory = libraryTrial ? '/games/massive-library' : furrowTrial ? '/games/massive-furrow' : '/games/massive';
const saveDirectory = `${gameDirectory}/saves`;
if (libraryTrial) {
  el('library-link').href = './';
  el('library-link').textContent = 'Campaign';
}
const coarse = matchMedia('(pointer: coarse)');
let touch = coarse.matches || navigator.maxTouchPoints > 0;
let running = false;
let xrSession = null;
let feedbackTimer;
const held = new Map();
const stickResets = [];
const touchActions = document.querySelectorAll('.actions button');
const attackButtons = document.querySelectorAll('[data-attack]');
let primaryAttack = 'sword';
let groundAttackArmed = false;
let fieldPointer = null;

function feedback(message) {
  el('feedback').textContent = message;
  el('feedback').hidden = false;
  clearTimeout(feedbackTimer);
  feedbackTimer = setTimeout(() => { el('feedback').hidden = true; }, 5000);
}

function showError(message) {
  const status = el('status');
  el('entrance').hidden = false;
  document.body.removeAttribute('data-playing');
  el('play').disabled = true;
  status.textContent = message;
  status.setAttribute('role', 'alert');
}

function action(name, down) {
  if (running) Module.ccall('eng_web_inject_action', null, ['string', 'number'], [name, Number(down)]);
}

function updateAttackControls() {
  for (const button of attackButtons) {
    const selected = primaryAttack === button.dataset.attack;
    button.setAttribute('aria-pressed', selected);
    button.toggleAttribute('data-armed', selected && groundAttackArmed);
  }
  el('attack-hint').textContent = groundAttackArmed ? 'Tap an enemy or the ground' : 'Tap an enemy';
}

function releaseAll() {
  for (const [button] of held) {
    action(button.dataset.action, false);
    button.classList.remove('pressed');
  }
  held.clear();
  stickResets.forEach((reset) => reset());
  fieldPointer = null;
  if (groundAttackArmed) {
    groundAttackArmed = false;
    updateAttackControls();
  }
}

function setTouch(value) {
  touch = value;
  const active = running && touch && !xrSession;
  document.body.toggleAttribute('data-touch', touch);
  el('touch').hidden = !active;
  el('map-button').hidden = !running || !!xrSession || (!touch && theater.clientWidth >= 870);
  el('touch-toggle').setAttribute('aria-pressed', touch);
  if (running) Module._eng_web_set_touch_active(Number(active));
  if (!active) releaseAll();
}

function joystick(node, move) {
  const knob = node.querySelector('span');
  let pointer = null;
  function update(event) {
    const r = node.getBoundingClientRect();
    const radius = r.width * .37;
    const dx = (event.clientX - r.left - r.width / 2) / radius;
    const dy = (event.clientY - r.top - r.height / 2) / radius;
    const scale = Math.max(1, Math.hypot(dx, dy));
    const x = dx / scale, y = dy / scale;
    knob.style.transform = `translate(${x * radius}px, ${y * radius}px)`;
    if (Math.hypot(x, y) < .12) move(0, 0);
    else move(x, -y);
  }
  function reset() {
    pointer = null;
    knob.style.transform = '';
    if (running) move(0, 0);
  }
  stickResets.push(reset);
  node.addEventListener('pointerdown', (event) => {
    if (pointer !== null) return;
    event.preventDefault();
    pointer = event.pointerId;
    node.setPointerCapture(pointer);
    update(event);
  });
  node.addEventListener('pointermove', (event) => { if (pointer === event.pointerId) update(event); });
  for (const name of ['pointerup', 'pointercancel', 'lostpointercapture']) {
    node.addEventListener(name, (event) => { if (pointer === event.pointerId) reset(); });
  }
}

function bindTouch() {
  joystick(el('move-stick'), (x, y) => Module._eng_web_set_touch_stick(x, y));
  for (const button of attackButtons) {
    button.addEventListener('click', () => {
      primaryAttack = button.dataset.attack;
      groundAttackArmed = true;
      updateAttackControls();
    });
  }
  canvas.addEventListener('pointerdown', (event) => {
    if (!running || !touch || xrSession || fieldPointer || event.button !== 0) return;
    event.preventDefault();
    fieldPointer = {id: event.pointerId, x: event.clientX, y: event.clientY, dragged: false};
    canvas.setPointerCapture(event.pointerId);
  });
  function moved(event) {
    return Math.hypot(event.clientX - fieldPointer.x, event.clientY - fieldPointer.y) > 12;
  }
  canvas.addEventListener('pointermove', (event) => {
    if (fieldPointer?.id === event.pointerId && moved(event)) fieldPointer.dragged = true;
  });
  canvas.addEventListener('pointerup', (event) => {
    if (fieldPointer?.id !== event.pointerId) return;
    const tapped = !fieldPointer.dragged && !moved(event);
    fieldPointer = null;
    if (!tapped) return;
    if (el('map-button').getAttribute('aria-pressed') === 'true') { pulse('map'); return; }
    const rect = canvas.getBoundingClientRect();
    const x = 2 * (event.clientX - rect.left) / rect.width - 1;
    const y = 1 - 2 * (event.clientY - rect.top) / rect.height;
    if (Math.abs(x) > 1 || Math.abs(y) > 1) return;
    Module._eng_web_attack_tap(x, y, Number(primaryAttack === 'spell'), Number(groundAttackArmed));
    if (groundAttackArmed) {
      groundAttackArmed = false;
      updateAttackControls();
    }
  });
  for (const name of ['pointercancel', 'lostpointercapture']) {
    canvas.addEventListener(name, (event) => {
      if (fieldPointer?.id === event.pointerId) fieldPointer = null;
    });
  }
  document.querySelectorAll('[data-action]').forEach((button) => {
    button.addEventListener('click', (event) => {
      if (event.detail === 0) pulse(button.dataset.action);
    });
    button.addEventListener('pointerdown', (event) => {
      if (held.has(button)) return;
      event.preventDefault();
      held.set(button, event.pointerId);
      button.setPointerCapture(event.pointerId);
      button.classList.add('pressed');
      action(button.dataset.action, true);
    });
    for (const name of ['pointerup', 'pointercancel', 'lostpointercapture']) {
      button.addEventListener(name, (event) => {
        if (held.get(button) !== event.pointerId) return;
        held.delete(button);
        button.classList.remove('pressed');
        action(button.dataset.action, false);
      });
    }
  });
  window.addEventListener('blur', releaseAll);
  document.addEventListener('visibilitychange', () => { if (document.hidden) releaseAll(); });
}

function resize() {
  if (running && !xrSession) {
    el('map-button').hidden = !touch && theater.clientWidth >= 870;
    Module._eng_web_resize(Math.round(theater.clientWidth), Math.round(theater.clientHeight));
  }
}

async function enterXR() {
  if (xrSession) { await xrSession.end(); return; }
  const button = el('xr');
  button.disabled = true;
  let session;
  try {
    session = await navigator.xr.requestSession('immersive-vr');
    const gl = Module.ctx || canvas.getContext('webgl2');
    await gl.makeXRCompatible();
    const layer = new XRWebGLLayer(session, gl, { framebufferScaleFactor: 0.8 });
    session.updateRenderState({ baseLayer: layer });
    const reference = await session.requestReferenceSpace('local');
    const fboId = Module.GL.getNewId(Module.GL.framebuffers);
    Module.GL.framebuffers[fboId] = layer.framebuffer;
    const head = Module._malloc(7 * 4), eyes = Module._malloc(64 * 4);
    const viewports = Module._malloc(8 * 4), hands = Module._malloc(24 * 4);
    const handData = new Float32Array(24);
    xrSession = session;
    setTouch(touch);
    button.textContent = 'Exit VR';
    session.addEventListener('end', () => {
      Module._eng_web_end_xr();
      Module.GL.framebuffers[fboId] = null;
      [head, eyes, viewports, hands].forEach((ptr) => Module._free(ptr));
      xrSession = null;
      button.textContent = 'Enter VR';
      setTouch(touch);
      resize();
      canvas.focus({ preventScroll: true });
    }, { once: true });
    function frame(_, xrFrame) {
      if (xrSession !== session) return;
      session.requestAnimationFrame(frame);
      const pose = xrFrame.getViewerPose(reference);
      if (!pose || pose.views.length !== 2) return;
      const { position: p, orientation: q } = pose.transform;
      Module.HEAPF32.set([p.x, p.y, p.z, q.x, q.y, q.z, q.w], head >> 2);
      pose.views.forEach((eye, i) => {
        const v = layer.getViewport(eye);
        const off = (eyes >> 2) + i * 32;
        Module.HEAPF32.set(eye.transform.inverse.matrix, off);
        Module.HEAPF32.set(eye.projectionMatrix, off + 16);
        Module.HEAP32.set([v.x, v.y, v.width, v.height], (viewports >> 2) + i * 4);
      });
      handData.fill(0);
      for (const input of session.inputSources) {
        const index = input.handedness === 'left' ? 0 : input.handedness === 'right' ? 12 : -1;
        const transform = xrFrame.getPose(input.gripSpace || input.targetRaySpace, reference)?.transform;
        if (index < 0 || !transform) continue;
        const { position: p, orientation: q } = transform;
        const pad = input.gamepad;
        handData.set([p.x, p.y, p.z, q.x, q.y, q.z, q.w,
          pad?.buttons[0]?.value || 0, pad?.buttons[1]?.value || 0,
          pad?.axes[2] ?? pad?.axes[0] ?? 0, pad?.axes[3] ?? pad?.axes[1] ?? 0,
          1 + (pad?.buttons[4]?.pressed ? 2 : 0) + (pad?.buttons[5]?.pressed ? 4 : 0)], index);
      }
      Module.HEAPF32.set(handData, hands >> 2);
      Module._eng_web_submit_xr_frame(fboId, head, eyes, viewports, hands);
    }
    session.requestAnimationFrame(frame);
  } catch (error) {
    if (session) await session.end().catch(() => {});
    feedback(`VR session could not start. ${error.message}`);
  } finally {
    button.disabled = false;
  }
}

async function setupGame() {
  const manifestResponse = await fetch('manifest.json');
  if (!manifestResponse.ok) throw new Error('The game manifest is missing.');
  const manifest = await manifestResponse.json();
  const fs = Module.FS;
  for (let i = 0; i < manifest.files.length; i += 16) {
    await Promise.all(manifest.files.slice(i, i + 16).map(async (path) => {
      const response = await fetch(path);
      if (!response.ok) throw new Error(`Could not load ${path}.`);
      const dest = path.startsWith(packagedGame + '/') ? gameDirectory + path.slice(packagedGame.length) : `/${path}`;
      fs.mkdirTree(dest.substring(0, dest.lastIndexOf('/')));
      fs.writeFile(dest, new Uint8Array(await response.arrayBuffer()));
    }));
  }
  let persistent = true;
  try {
    fs.mkdirTree(saveDirectory);
    fs.mount(Module.IDBFS, {}, saveDirectory);
    await new Promise((resolve, reject) => fs.syncfs(true, (error) => error ? reject(error) : resolve()));
  } catch {
    persistent = false;
  }
  const resume = fs.analyzePath(`${saveDirectory}/massive-a.engb`).exists || fs.analyzePath(`${saveDirectory}/massive-b.engb`).exists;
  el('status').textContent = persistent ? '' : 'Browser storage is unavailable. Progress lasts until you close this tab.';
  el('play').firstChild.textContent = resume ? 'Continue journey ' : 'Begin journey ';
  if (resume) {
    el('menu-chapter').textContent = 'Campaign';
    el('menu-region').textContent = 'Your journey';
    el('menu-story').textContent = 'Return to your last checkpoint.';
  }
  if (furrowTrial && !resume) {
    el('menu-region').textContent = 'The Last Furrow';
    el('menu-story').textContent = 'Walk to the coffer beside the farm. Open the Armory to equip what you find.';
  }
  if (libraryTrial && !resume) {
    el('menu-region').textContent = 'The Ashwick Library';
    el('menu-story').textContent = 'All ten grimoires are open. Prepare a mastered spell and take it onto the Toll Road.';
  }
  el('play').disabled = false;
  el('play').addEventListener('click', () => {
    document.body.setAttribute('data-playing', '');
    const seedArg = libraryTrial ? '39051' : furrowTrial ? '662047' : new URLSearchParams(location.search).get('seed');
    const seed = /^[1-9][0-9]{0,9}$/.test(seedArg || '') && Number(seedArg) <= 2147483646
      ? seedArg : String(crypto.getRandomValues(new Uint32Array(1))[0] % 2147483646 + 1);
    try {
      const result = Module.callMain(['--repo-root', '/', '--game', gameDirectory, '--seed', seed,
        '--width', String(theater.clientWidth), '--height', String(theater.clientHeight)]);
      if (result) throw new Error('Massive could not start.');
    } catch (error) {
      if (error !== 'unwind') { showError(error.message || String(error)); return; }
    }
    running = true;
    canvas.focus({ preventScroll: true });
    el('entrance').hidden = true;
    el('fullscreen').hidden = !theater.requestFullscreen;
    el('new-seed').hidden = false;
    el('touch-toggle').hidden = !(coarse.matches || navigator.maxTouchPoints > 0);
    el('tools-button').hidden = false;
    el('book-button').hidden = false;
    el('armory-button').hidden = false;
    setTouch(touch);
    if (!persistent) feedback('Browser storage is unavailable. Checkpoints last for this tab.');
    navigator.xr?.isSessionSupported('immersive-vr').then((supported) => { el('xr').hidden = !supported; }).catch(() => {});
  }, { once: true });
}

var Module = window.Module = {
  canvas, noInitialRun: true,
  onGrimoire(open, card) { renderGrimoire(open, card); },
  readGrimoireChoice() { return bookCommands.shift() || 0; },
  onArmory(open, equipped, card, item, rarity, flags) {
    const rack = el('armory');
    const lines = card.split('\n');
    const attack = document.querySelector('[data-attack="sword"]');
    attack.textContent = lines[11];
    attack.setAttribute('aria-label', 'Attack with ' + lines[11]);
    attack.dataset.weapon = String(equipped);
    const iconPosition = (id) => ((id - 1) % 16 * 100 / 15) + '% ' + (Math.floor((id - 1) / 16) * 100 / 3) + '%';
    attack.style.setProperty('--weapon-position', iconPosition(equipped));
    if (!open || xrSession) {
      if (rack.open) { rack.close(); canvas.focus({preventScroll:true}); }
      return;
    }
    const ids = ['arm-name','arm-grade','arm-damage','arm-reach','arm-tempo','arm-armor','arm-training','arm-points','arm-trait','arm-number','arm-weights'];
    ids.forEach((id, i) => { el(id).textContent = lines[i]; });
    el('arm-trained').textContent = lines[12];
    el('arm-icon').style.backgroundPosition = iconPosition(item);
    rack.dataset.rarity = String(rarity);
    rack.querySelectorAll('.arm-families button').forEach((btn, i) =>
      btn.setAttribute('aria-pressed', String(i === Math.floor((item - 1) / 16))));
    const button = (cmd) => rack.querySelector('[data-rack="arm_' + cmd + '"]');
    button('equip').disabled = !(flags & 1);
    button('salvage').disabled = !(flags & 2);
    button('salvage').textContent = flags & 8 ? 'Confirm salvage' : 'Salvage';
    button('str').disabled = button('agi').disabled = !(flags & 4);
    if (!rack.open) { releaseAll(); rack.showModal(); }
  },
  onCombatHud(life, focus, sword, spell, recovery, dodge, cost, use, map, place, quest, target, spoils) {
    const write = (id, value) => { if (el(id).textContent !== value) el(id).textContent = value; };
    write('hud-vitals', `Life ${life}/100. Focus ${focus}/68. Weapon mastery ${sword}. Spell mastery ${spell}.`);
    write('hud-quest', `${place}. ${quest}`);
    write('hud-target', target);
    write('hud-loot', spoils);
    if (el('map-button').getAttribute('aria-pressed') !== String(!!map)) el('map-button').setAttribute('aria-pressed', !!map);
    if (!touch) return;
    for (const button of touchActions) {
      const level = button.dataset.attack ? recovery : (button.dataset.action === 'jump' ? dodge : 0);
      if (button.dataset.recovery !== String(level)) {
        button.dataset.recovery = level;
        button.style.setProperty('--recovery', `${level * 12.5}%`);
      }
      button.toggleAttribute('data-unavailable', button.dataset.attack === 'spell' && focus < cost || button.dataset.action === 'interact' && !use);
    }
  },
  printErr(message) {
    console.warn(message);
    if (/Runtime error|Boot (error|failed)|Aborted/.test(message)) showError(message);
  },
  onAbort(reason) { showError(`The WebAssembly runtime stopped. ${reason}`); },
  onRuntimeInitialized() { setupGame().catch((error) => showError(error.message)); },
};

canvas.addEventListener('contextmenu', (event) => event.preventDefault());
const guide = el('guide');
let confirmSeed = false;
function pulse(name) { action(name, true); action(name, false); }
function openGuide() {
  if (guide.open || el('armory').open || el('grimoire').open) return;
  releaseAll();
  action('_menu_pause', true);
  guide.showModal();
}
for (const id of ['menu-controls','tools-button']) el(id).addEventListener('click', openGuide);
el('close-guide').addEventListener('click', () => guide.close());
guide.addEventListener('close', () => {
  action('_menu_pause', false);
  confirmSeed = false;
  el('new-seed').textContent = 'New seed';
  if (running) canvas.focus({preventScroll:true});
});
el('new-seed').addEventListener('click', () => {
  if (confirmSeed) { guide.close(); action('_menu_pause',false); pulse('new_campaign'); }
  else { confirmSeed = true; el('new-seed').textContent = 'Confirm new seed'; }
});
const bookCommands = [];
let bookChapter = 0;
const bookDialog = el('grimoire');
function renderGrimoire(open, text) {
  const l = text.split('\n');
  const id = Number(l[1]), school = Math.floor((id - 1) / 10);
  const attack = document.querySelector('[data-attack="spell"]');
  attack.textContent = l[0];
  attack.setAttribute('aria-label', 'Cast ' + l[0]);
  attack.style.setProperty('--school-position', ((Number(l[22]) - 1) * 100 / 15) + '% 0%');
  if (!open || xrSession) {
    if (bookDialog.open) { bookDialog.close(); canvas.focus({preventScroll:true}); }
    bookCommands.length = 0;
    return;
  }
  const schoolPicker = el('book-school');
  const levels = l[21].split(',');
  l[19].split('\t').forEach((name, i) => {
    if (!schoolPicker.options[i]) schoolPicker.add(new Option('', String(i)));
    schoolPicker.options[i].textContent = name + (Number(levels[i]) ? ' · ' + levels[i] + '/10' : ' · undiscovered');
  });
  schoolPicker.value = String(school);
  const list = el('book-chapters');
  l[20].split('\t').forEach((name, i) => {
    let b = list.children[i];
    if (!b) {
      b = document.createElement('button'); b.type = 'button'; list.append(b);
      b.addEventListener('click', () => bookCommands.push(Number(b.dataset.id)));
    }
    const n = school * 10 + i + 1;
    b.dataset.id = String(n); b.dataset.locked = String(i >= Number(l[3]));
    b.textContent = String(i + 1).padStart(2, '0') + '  ' + name;
    b.setAttribute('aria-pressed', String(n === id));
  });
  el('book-volume').textContent = l[4];
  el('book-seal').style.backgroundPosition = (school * 100 / 15) + '% 0%';
  el('book-level').textContent = l[8];
  el('book-spell').textContent = l[5];
  el('book-effect').textContent = l[6];
  el('book-progress').textContent = l[9];
  el('book-cost').textContent = l[10] + ' Focus per cast';
  el('book-wide').textContent = l[11] + ' · Reach';
  el('book-deep').textContent = l[12] + ' · Potency';
  el('book-wide').setAttribute('aria-pressed', String(l[13] === '1'));
  el('book-deep').setAttribute('aria-pressed', String(l[13] === '2'));
  el('book-forms').disabled = Number(l[7]) < 5 || l[15] !== '1';
  el('book-signature').textContent = (Number(l[7]) < 5 ? 'Forms open at mastery 5. ' : '') + l[18];
  el('book-status').textContent = l[17] || l[16];
  el('book-prepare').disabled = l[15] !== '1' || id === Number(l[14]);
  el('book-prepare').textContent = id === Number(l[14]) ? 'Prepared' : 'Prepare';
  bookChapter = id;
  if (!bookDialog.open) { releaseAll(); bookDialog.showModal(); }
}
el('book-school').addEventListener('change', event => bookCommands.push(Number(event.target.value) * 10 + 1));
el('book-button').addEventListener('click', () => pulse('grimoire'));
el('book-close').addEventListener('click', () => bookCommands.push(-4));
el('book-wide').addEventListener('click', () => bookCommands.push(-1));
el('book-deep').addEventListener('click', () => bookCommands.push(-2));
el('book-prepare').addEventListener('click', () => {
  if (bookChapter) { bookCommands.push(-3); primaryAttack = 'spell'; groundAttackArmed = false; updateAttackControls(); }
});
bookDialog.addEventListener('cancel', event => { event.preventDefault(); bookCommands.push(-4); });
window.addEventListener('keydown', event => {
  if (!running || guide.open || el('armory').open || xrSession) return;
  if (event.code === 'KeyG' || (bookDialog.open && event.code === 'Escape')) {
    event.preventDefault(); event.stopImmediatePropagation();
    if (!event.repeat) { if (bookDialog.open) bookCommands.push(-4); else pulse('grimoire'); }
  }
}, true);
el('armory-button').addEventListener('click', () => pulse('armory'));
for (const button of el('armory').querySelectorAll('[data-rack]')) {
  button.addEventListener('click', () => pulse(button.dataset.rack));
}
el('armory').addEventListener('cancel', (event) => {
  event.preventDefault();
  pulse('arm_close');
});
window.addEventListener('keydown', (event) => {
  if (event.code === 'Escape' && el('armory').open) {
    event.preventDefault(); event.stopImmediatePropagation();
    if (!event.repeat) pulse('arm_close');
    return;
  }
  if (event.code === 'KeyI' && running && !guide.open && !el('grimoire').open && !xrSession && !event.repeat) {
    event.preventDefault(); event.stopImmediatePropagation(); pulse('armory');
  }
}, true);
el('map-button').addEventListener('click', () => { pulse('map'); canvas.focus({preventScroll:true}); });
window.addEventListener('keydown', (event) => {
  if (event.code === 'KeyH' && running && !xrSession && !event.repeat) {
    event.preventDefault(); event.stopImmediatePropagation();
    if (guide.open) guide.close(); else openGuide();
  }
}, true);
el('fullscreen').addEventListener('click', () => {
  const request = document.fullscreenElement ? document.exitFullscreen() : el('shell').requestFullscreen();
  request.catch((error) => feedback(`Fullscreen is unavailable. ${error.message}`));
  canvas.focus();
});
el('touch-toggle').addEventListener('click', () => { setTouch(!touch); guide.close(); });
el('xr').addEventListener('click', enterXR);
new ResizeObserver(resize).observe(theater);
setTouch(touch);
bindTouch();

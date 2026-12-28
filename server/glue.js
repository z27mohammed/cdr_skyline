/* Connects the pure verifier to FiveM. The Lua side decides who may play; this side only answers "what did these buttons
 * score?". Results go back as a local event, which clients cannot trigger. */
(() => {
  'use strict';
  const crypto = require('crypto');
  const verifier = globalThis.CdrSkyline.Verifier({
    now: () => Number(process.hrtime.bigint() / 1000000n), clock: () => Number(process.hrtime.bigint()) / 1e6,
    token: () => crypto.randomBytes(18).toString('base64'), seed: () => crypto.randomBytes(4).readUInt32LE(0),
  });
  let ticker = null;                   // the tick handler exists only while there is something to check
  const work = () => { if (!verifier.tick()) { clearTick(ticker); ticker = null; } };
  setInterval(() => verifier.sweep(), 60000);

  exports('vStart', (player) => verifier.start(player));
  exports('vCancel', (player) => { verifier.cancel(player); return true; });
  exports('vPause', (player, on) => { verifier.pause(player, on === true); return true; });
  /* returns false when the run was accepted for checking, else the reason it was refused */
  exports('vSubmit', (player, tok, log) => {
    const why = verifier.submit(player, tok, log, (r) => emit('cdr_skyline:int:verified', tok, { ok: r.ok, reason: r.reason || false, score: r.score || 0, floors: r.floors || 0, active: r.active || 0, flags: (r.flags || []).join(',') }));
    if (!why && ticker === null) ticker = setTick(work);
    return why || false;
  });
})();

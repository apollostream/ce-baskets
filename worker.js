// Runs the calculations away from the page, so that the page never freezes.
// First answers go out at once; margins follow, one replicate at a time, and stop if a newer question arrives.
(function () {
  const latest = {}, queue = [];
  let model = null, running = false;

  async function load(url) {
    const r = await fetch(url);
    if (!r.ok) throw new Error('download');
    const total = +r.headers.get('content-length') || 0, read = r.body.getReader(), parts = [];
    let got = 0;
    for (let c; !(c = await read.read()).done;) { parts.push(c.value); got += c.value.length; postMessage({ type: 'progress', got, total }); }
    let blob = new Blob(parts);
    const top = new Uint8Array(await blob.slice(0, 2).arrayBuffer());
    if (top[0] === 31 && top[1] === 139) blob = await new Response(blob.stream().pipeThrough(new DecompressionStream('gzip'))).blob();
    model = Engine.open(await blob.arrayBuffer());
    postMessage({ type: 'ready' });
  }

  function pump() {
    while (queue.length && latest[queue[0].kind] !== queue[0].id) queue.shift();
    const q = queue[0];
    if (!q) { running = false; return; }
    if (q.r < q.job.reps) q.job.margin(++q.r);
    if (q.r >= q.job.reps) { queue.shift(); postMessage({ type: 'margins', kind: q.kind, id: q.id, margins: q.job.finish() }); }
    setTimeout(pump, 0);
  }

  onmessage = async e => {
    const q = e.data;
    if (q.type === 'load') {
      try { await load(q.url); } catch (x) { postMessage({ type: 'failed', old: typeof DecompressionStream === 'undefined' }); }
      return;
    }
    latest[q.kind] = q.id;
    try {
      if (q.kind === 'income') { postMessage({ type: 'answer', kind: q.kind, id: q.id, result: Engine.income(model, q.h, q.similar) }); return; }
      const job = q.kind === 'spending' ? Engine.spending(model, q.h, q.spend, q.givenHousing) : Engine.wealth(model, q.h, q.own, q.spent, q.similar);
      postMessage({ type: 'answer', kind: q.kind, id: q.id, result: job.result });
      queue.push({ kind: q.kind, id: q.id, job, r: 0 });
      if (!running) { running = true; setTimeout(pump, 0); }
    } catch (x) { postMessage({ type: 'refused', kind: q.kind, id: q.id, message: x.message }); }
  };
})();

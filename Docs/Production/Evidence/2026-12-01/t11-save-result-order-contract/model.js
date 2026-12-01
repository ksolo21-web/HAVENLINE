// Contract model only: does not exercise Godot or the disk writer.
function settle(initial, route, running, successor, eligible = true) {
  const s = {disk: initial, lastGood: initial, rendered: successor?.name ?? running?.name ?? initial, stopped: false, captures: [], outcomes: []};
  function consume(commit) {
    s.outcomes.push(commit.ok ? "ok:" + commit.name : "error:" + commit.name);
    if (commit.ok) {
      s.disk = commit.name;
      s.lastGood = commit.name;
    } else {
      s.rendered = s.lastGood;
      s.stopped = true;
    }
  }
  if (running) consume(running);
  if (!successor || s.stopped || (route === "poll" && !eligible)) return s;
  s.captures.push(successor.name);
  if (route === "flush") consume(successor);
  return s;
}
const ok = name => ({name, ok:true});
const fail = name => ({name, ok:false});
const cases = [
  ["pause A commits then B fails", "flush", ok("A"),fail("B"),true,["A","A",true,["B"],["ok:A","error:B"]]],
  ["pause A fails then B must not run", "flush",fail("A"),ok("B"),true,["S0","S0",true,[],["error:A"]]],
  ["poll A fails with dirty eligible B", "poll",fail("A"),ok("B"),true,["S0","S0",true,[],["error:A"]]],
  ["poll A succeeds with eligible B", "poll",ok("A"),ok("B"),true,["A","B",false,["B"],["ok:A"]]],
  ["poll hold still observes completed A", "poll",ok("A"),ok("B"),false,["A","B",false,[],["ok:A"]]],
  ["pause ignores hold and commits latest", "flush",ok("A"),ok("B"),false,["B","B",false,["B"],["ok:A","ok:B"]]],
  ["pause failure from idle", "flush",null,fail("B"),true,["S0","S0",true,["B"],["error:B"]]],
  ["poll running failure without successor", "poll",fail("A"),null,true,["S0","S0",true,[],["error:A"]]]
];
for (const [name, route, running, successor, eligible, expected] of cases) {
  const s = settle("S0",route,running,successor,eligible);
  const actual = [s.disk,s.rendered,s.stopped,s.captures,s.outcomes];
  if (JSON.stringify(actual) !== JSON.stringify(expected) || s.lastGood!==s.disk) throw Error(name+": "+JSON.stringify(actual));
}
console.log(`RESULT: PASS (${cases.length} contract cases)`);

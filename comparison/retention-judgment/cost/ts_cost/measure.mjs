import inspector from "node:inspector";

const count = Number(process.argv[2]);
const calls = Number(process.argv[3]);
const dist = new URL("../../../../retention/typescript/dist/", import.meta.url);
const { judgeErasureBy } = await import(new URL("index.js", dist));

const members = (prefix) => new Set(Array.from({ length: count }, (_, index) => prefix + index));
const activeBases = members("a");
const branchRoots = members("r");
const futureUses = members("f");
const outstandingEffects = members("e");
const outstandingSignals = members("s");
const membership = {
  activeBasis: (basis) => activeBases.has(basis),
  branchRoot: (target) => branchRoots.has(target),
  futureUse: (target) => futureUses.has(target),
  outstandingEffect: (target) => outstandingEffects.has(target),
  outstandingSignal: (target) => outstandingSignals.has(target),
};
const equalities = { sameObservation: (left, right) => left === right };
const recoverability = { kind: "source", key: "source" };
const requests = Array.from({ length: calls }, (_, step) => ({
  target: "t" + step,
  targetBasis: "b" + step,
  removedObservations: [],
  preservedObservations: [],
}));

const session = new inspector.Session();
session.connect();
const post = (method, params) =>
  new Promise((resolve, reject) => {
    session.post(method, params, (error, result) => (error ? reject(error) : resolve(result)));
  });

await post("Profiler.enable");
await post("Profiler.startPreciseCoverage", { callCount: true, detailed: true });
await post("Profiler.takePreciseCoverage");
let dematerialized = 0;
for (const request of requests) {
  if (judgeErasureBy(request, membership, recoverability, equalities).kind === "dematerialize") {
    dematerialized += 1;
  }
}
const { result } = await post("Profiler.takePreciseCoverage");
if (dematerialized !== calls) throw new Error("judgeErasureBy did not dematerialize an absent target");

let blocks = 0;
for (const script of result) {
  if (!script.url.includes("/retention/typescript/dist/") && !script.url.endsWith("/ts_cost/measure.mjs")) continue;
  for (const entry of script.functions) {
    for (const range of entry.ranges) blocks += range.count;
  }
}
console.log(JSON.stringify({ count, blocks }));

import inspector from "node:inspector";

const count = Number(process.argv[2]);
const dist = new URL("../../../../application/typescript/dist/", import.meta.url);
const { apply, keyedBlocksOf } = await import(new URL("index.js", dist));

const keys = Array.from({ length: count }, (_, index) => "k" + index);
const built = keyedBlocksOf(keys.map((key, index) => [key, index]));
if (built.kind !== "built") throw new Error("construction failed");

const session = new inspector.Session();
session.connect();
const post = (method, params) =>
  new Promise((resolve, reject) => {
    session.post(method, params, (error, result) => (error ? reject(error) : resolve(result)));
  });

await post("Profiler.enable");
await post("Profiler.startPreciseCoverage", { callCount: true, detailed: true });
await post("Profiler.takePreciseCoverage");
let found = 0;
for (let step = 0; step < count; step += 1) {
  if (apply(built.blocks, keys[(step * 7919) % count]).kind === "value") found += 1;
}
const { result } = await post("Profiler.takePreciseCoverage");
if (found !== count) throw new Error("apply did not return a value for a present key");

let blocks = 0;
for (const script of result) {
  if (!script.url.includes("/application/typescript/dist/")) continue;
  for (const entry of script.functions) {
    for (const range of entry.ranges) blocks += range.count;
  }
}
console.log(JSON.stringify({ count, blocks }));

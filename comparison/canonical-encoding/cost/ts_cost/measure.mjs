import inspector from "node:inspector";

const operation = process.argv[2];
const count = Number(process.argv[3]);
const calls = Number(process.argv[4]);
const dist = new URL("../../../../encoding/typescript/dist/", import.meta.url);
const { canonicalBytes, decodeCanonical, normalizeResiduals } = await import(new URL("index.js", dist));

const scattered = (index) => (index * 7919) % count;
const pad = (index) => String(index).padStart(6, "0");
const array = {
  kind: "array",
  items: Array.from({ length: count }, (_, index) => ({ kind: "string", value: "v" + pad(index) })),
};
const object = {
  kind: "object",
  fields: Array.from({ length: count }, (_, index) => ["k" + pad(scattered(index)), { kind: "null" }]),
};
const residuals = Array.from({ length: count }, (_, index) => ({ kind: "string", value: "v" + pad(scattered(index)) }));
const encoder = new TextEncoder();
const arrayBytes = encoder.encode("[" + Array.from({ length: count }, (_, index) => '"v' + pad(index) + '"').join(",") + "]");
const objectBytes = encoder.encode("{" + Array.from({ length: count }, (_, index) => '"k' + pad(index) + '":null').join(",") + "}");

const operations = {
  canonical_bytes_array: () => canonicalBytes(array),
  canonical_bytes_object: () => canonicalBytes(object),
  decode_canonical_array: () => decodeCanonical(arrayBytes),
  decode_canonical_object: () => decodeCanonical(objectBytes),
  normalize_residuals: () => normalizeResiduals(residuals),
};
const call = operations[operation];
if (call === undefined) throw new Error("unknown operation " + operation);

const session = new inspector.Session();
session.connect();
const post = (method, params) =>
  new Promise((resolve, reject) => {
    session.post(method, params, (error, result) => (error ? reject(error) : resolve(result)));
  });

await post("Profiler.enable");
await post("Profiler.startPreciseCoverage", { callCount: true, detailed: true });
await post("Profiler.takePreciseCoverage");
const results = [];
for (let step = 0; step < calls; step += 1) results.push(call());
const { result } = await post("Profiler.takePreciseCoverage");
if (!results.every((entry) => entry.ok)) throw new Error(operation + " returned a failure");
if (operation === "normalize_residuals" && results[0].value.length !== count) {
  throw new Error("normalize_residuals lost an element");
}

let blocks = 0;
for (const script of result) {
  if (!script.url.includes("/encoding/typescript/dist/")) continue;
  for (const entry of script.functions) {
    for (const range of entry.ranges) blocks += range.count;
  }
}
console.log(JSON.stringify({ operation, count, blocks }));

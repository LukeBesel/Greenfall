// From here run node tidewell.mjs then node tidewell_review.mjs (Node 22.2 or later).
import { inspect } from "./inspect.mjs";
import { compare } from "./compare.mjs";

const views = [
  [0.63,0.54,1],
  [0.63,0.81,1],
  [0.54,0.42,1],
  [0.51,1,1],
  [0.61,1.07,-1],
  [0.67,0.59,1],
  [-0.61,0.79,1],
  [0.42,0.78,1],
  [0.83,0.58,1]
];
inspect("tidewell", views);
// Left and right in each pair share the angle, scale and clay finish.
compare("tidewell", [
  "Barrel_01", "plastic_jerrycan", "lifebuoy",
  "barrel_03", "old_tyre", "wooden_crate_02",
  "metal_jerrycan", "plastic_jerrycan", "wooden_crate_02"
], views);

// From here run node rime.mjs then node rime_review.mjs (Node 22.2 or later).
import { inspect } from "./inspect.mjs";
import { compare } from "./compare.mjs";

const views = [
  [0.56,0.43,1],
  [0.66,0.48,1],
  [0.33,0.83,1],
  [0.42,0.84,1],
  [0.67,0.49,1],
  [0.68,0.51,1],
  [0.61,0.7,1],
  [1,0.88,-0.5],
  [-0.69,0.45,1]
];
inspect("rime", views);
// Left and right in each pair share the angle, scale and clay finish.
compare("rime", [
  "barrel_03", "small_lpg_tank", "cement_bag",
  "metal_toolbox", "propane_tank", "wooden_crate_02",
  "plastic_crate_01", "industrial_pastic_container", "portable_generator"
], views);

// From here run node anvil.mjs then node anvil_review.mjs (Node 22.2 or later).
import { inspect } from "./inspect.mjs";
import { compare } from "./compare.mjs";

const views = [
  [0.79,0.61,1],
  [0.61,0.93,1],
  [0.32,0.91,1],
  [0.52,0.7,1],
  [0.45,1.04,1],
  [-0.23,0.6,1],
  [0.54,1.22,1],
  [0.78,0.64,1],
  [0.54,0.88,1]
];
inspect("anvil", views);
// Left and right in each pair share the angle, scale and clay finish.
compare("anvil", [
  "Barrel_01", "wooden_crate_02", "tire_pump",
  "Barrel_01", "rusted_wheel_rim_02", "barrel_03",
  "tire_pump", "old_tyre", "old_tyre"
], views);

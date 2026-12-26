import { writeFileSync } from "node:fs";
import { each, fieldGLB, ink, models, ring, spin } from "./field_kit.mjs";

// Ochre Pit, service side of the haul road. Dimensions in millimetres.
// A common fleet of yellow machines has been kept running with faded
// blue-green replacements, bare repairs and parts from other trucks.
const paint="pc38736", sun="pdca23e", yellow="pe6af48", faded="paf7636";
const teal="p336965", blue="p365263", white="pddd3b3", red="pa2452b";
const iron="m393d3c", track="m252a2b", steel="m666767", tin="m949189", worn="mb2a786";
const rust="m85472d", brass="cb7804d", copper="cad5a32", sand="c856346";
const tire="r242625", pitch="r141b1e", wrap="r543936", rubber="r343534";
const plank="w9e6739", split="wcb9a61", timber="w66432e", kraft="ab29161";
const mineral="c51514a", ore="c80503c", oxide="c4f7670", stone="c635549";
const pair=[-1,1],top=[-90,0,0],down=[90,0,0],axle=[0,0,-90],front=[90,0,0];

function oreSkip(m) {
  // Half-full cast ore bin. Shifted cradle, torn lift ear and a load
  // of copper ore, with the darker oxide faces turned into the sun.
  if(m.far) {
    m.shell([0,0,0],[[0,544,332,0],[331,795,482,0],[361,795,482,0]], [paint,iron],[],mineral);
    for(const s of pair) m.drum([s*131,354,0],95,74,5,s<0?ore:stone);
    m.box([0,184,207],[608,60,28],iron,0,[13,0,0]);
    return;
  }
  const c=m.low?0:29;
  m.shell([0,0,0],[[36,532,325,c],[309,773,453,c],[321,811,481,c],
    [364,798,472,c],[364,735,414,c],[316,704,403,c]],
    [paint,rust,iron,worn,track],[],mineral,[.11,.7,.45,.68,.31]);
  for(const s of pair) {
    m.box([s*201,31,0],[75,62,394],iron);
    if(m.mid) {
      m.box([s*201,21,0],[45,29,399],track);
      m.box([s*262,182,0],[99,31,404],steel,0,[0,0,-s*70]);
      m.drum([s*351,226,6],63,88,8,iron,axle,rust);
      m.drum([s*392,226,6],43,34,7,steel,axle,tin);
      if(m.near) m.stamp([s*410,226,6],52,52,ink.bolt,tin,[0,s*90,0]);
    }
    // Splayed ribs align with the folded lip of the bucket.
    for(const side of pair) {
      m.box([side*224,178,s*202],[41,299,32],faded,0,[s*13,0,-side*7]);
      if(m.near && s>0) {
        m.box([side*224,177,s*219],[21,278,13],worn,0,[s*13,0,-side*7]);
        m.drum([side*302,342,s*238],11,17,5,steel,front);
      }
    }
    if(m.mid) {
      m.box([0,68,s*174],[568,57,33],rust,0,[12*s,0,0]);
      m.box([0,207,s*212],[248,101,17],s>0?blue:rust,0,[12*s,0,0]);
      m.stamp([0,205,s*222],182,77,s>0?ink.caution:ink.tag,white,[12,s>0?0:180,0]);
    }
  }
  // Sealed foot of the load, with distinct facets breaking the top edge.
  const rocks=[[-222,27,100,107,ore],[47,-71,117,93,stone],[210,58,108,122,mineral],
    [-92,74,73,87,oxide],[279,-81,69,71,ore],[-221,-117,60,89,mineral],
    [41,115,61,72,ore],[-32,-142,52,82,oxide],[138,19,70,124,stone]];
  for(const [i,[x,z,r,h,color]] of rocks.slice(0,m.choose(2,3,5,8)).entries()){
    m.turn([x,303,z],[[0,r*.67],[h*.54,r],[h,r*.53]],m.mid?5:4,color,[i%3*12-9,i*59,i%4*7-12]);
  }
  if(m.near) {
    m.tube([[297,327,-102],[406,364,-128],[442,371,-44],[399,321,88],[351,327,102]],14,4,steel);
    m.box([-81,377,216],[240,15,49],tin,0,[21,1,-7]);
  }
}

const parts={
  ochre_ore_skip: oreSkip
};

const pack = models(parts);
writeFileSync(new URL("../ochre.glb",import.meta.url),fieldGLB(pack));

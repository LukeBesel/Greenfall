import { writeFileSync } from "node:fs";
import { each, fieldGLB, ink, models, ring, spin } from "./field_kit.mjs";

// Tidewell fishing harbour. Weathered deck paint, old salt stains,
// twisted pot wire and the sun-bleached net mends of a working fleet.
// Dimensions in millimetres. Original geometry, no external mesh imports.
const blue="p33596a", green="p2f716b", pale="p9bb1a5", old="p637d75", chalk="pcac4a9";
const sun="pd79a45", red="pa3422c", coral="pc96640", yellow="pdaaa5c";
const iron="m333c3c", steel="m6d7c7a", zinc="ma4a698", rust="m86452c", bronze="ca66d39";
const pine="wa67548", ash="w98633f", oak="w694635", wood="wcfaa72";
const tire="r1f272a", net="r23514e", rope="rbd9d68", tar="r3a3530", web="r3b7472";
const dark="r192728", kelp="r525934", paper="rdbc693", salt="r98a498", bottle="g3b7f76";
const pair=[-1,1],top=[-90,0,0],down=[90,0,0],axle=[0,0,-90],front=[90,0,0];

function crabPot(m) {
  // A low steel pot with a sunken web funnel and ballast still on board.
  // The bottom skirt is packed with weed and torn mesh, not an empty cage.
  if(m.far) {
    m.turn([0,0,0],[[0,393],[56,393],[279,341],[302,341],[302,132]],8,
      [iron,net,coral,old],[],dark);
    return;
  }
  const n=m.low?8:10;
  m.turn([0,0,0],m.low?[[0,387],[53,387],[284,334],[303,334],[303,147],[251,128]]:
    [[0,367],[33,387],[78,377],[267,325],[286,322],[299,139],[186,92]],
    n,m.low?[iron,net,coral,old,salt]:[steel,iron,net,web,old,tar],[],dark);
  const bands=m.low?6:7;
  for(let i=0;i<bands;i++)m.at([0,0,0],[0,360*i/bands,0],()=>{
    m.beam([394,38,0],[323,292,0],m.mid?19:38,27,i%3?steel:rust);
    if(m.mid){
      m.beam([329,288,0],[124,308,0],18,18,steel);
      if(m.near) {
        // Alternating laces over the steel hoops.
        const side=i%2?1:-1;
        m.beam([359,61,side*137],[330,259,0],12,11,i%3?web:rope);
      }
    }
  });
  if(m.low)return;
  for(const [y,r,width,color] of [[38,386,19,iron],[287,329,21,coral],[307,130,15,rope]]){
    m.tube(ring(10,(x,z)=>[x*r,y,z*r]),width,3,color,true);
  }
  // Brass catch, weathered inventory strip and the remains of a tether.
  m.box([0,231,338],[148,79,24],blue,0,[12,0,0]);
  m.stamp([0,228,352],106,53,ink.tag,paper,[12,0,0]);
  if(m.near){
    m.tube([[-247,264,-181],[-212,321,-177],[-40,343,-233],[81,322,-181],
      [278,330,-72],[316,292,-34]],12,4,rope);
    m.drum([172,330,-129],41,126,7,sun,[29,0,-90]);
    m.drum([-134,331,-204],35,91,6,chalk,[-17,0,-90]);
    m.box([0,289,346],[46,53,41],bronze);
    m.stamp([0,289,368],32,32,ink.bolt,zinc);
  }
}

const parts={
  tidewell_crab_pot: crabPot
};

const pack = models(parts);
writeFileSync(new URL("../tidewell.glb",import.meta.url),fieldGLB(pack));

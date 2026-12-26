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
    m.beam([384,38,0],[322,292,0],m.mid?19:38,27,i%3?steel:rust);
    if(m.mid){
      m.beam([329,288,0],[124,308,0],18,18,steel);
      if(m.near) {
        // Alternating laces over the steel hoops.
        const side=i%2?1:-1;
        m.beam([347,43,side*132],[326,274,0],12,11,i%3?web:rope);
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

function netBundle(m) {
  // Seine net pulled tight round the catch, then torn at the cork line.
  // Follow the same bunched stations for the folds and both lays of twine.
  const cloth="r40665d",shadow="r283f3c";
  if(m.far) {
    m.shell([0,0,0],[[0,502,274,43],[98,621,369,85],[235,423,226,86,10,-18]],cloth);
    m.box([-71,139,0],[57,239,363],net);
    m.box([75,195,118],[158,68,93],coral);
    return;
  }
  const rows=m.mid?[[-326,87,58,85,33],[-202,121,125,182,7],[-56,132,132,174,-10],
    [81,111,123,204,4],[212,118,121,152,23],[298,78,62,88,-14]]:
    [[-323,87,53,92,32],[-143,125,132,188,0],[122,118,121,196,6],[296,80,65,95,-18]];
  const sides=m.mid?10:8;
  const fabrics=rows.map(([x,y,r,w,d],i)=>ring(sides,(a,b,k)=>[
    Math.min(m.low?-28:-8,(r+Math.sin(k*4+i)*7)*a-y),x,d+(w+Math.sin(k*11+i)*9)*b]));
  m.at([0,0,0],axle,()=>{
    m.loft(fabrics,m.low?cloth:[shadow,cloth,net,cloth,shadow],net,.11);
    if(m.low) {
      for(const [i,x] of [[0,-132],[1,138]]){
        m.tube(fabrics[i+1].map(p=>[p[0],x,p[2]]),14,3,rope,true);
      }
      return;
    }
    // Crossing lines wrap right over the sides. Do not saw through the base.
    for(const dir of pair)for(const start of (m.near?[1,2,3,4,5]:[1,2,3,4])){
      const path=fabrics.map((r,i)=>{
        const k=(dir===1 ? start+i : 10-start-i)+10;
        const p=r[k%10],a=k*Math.PI*.2;
        return [Math.min(-6,p[0]+Math.cos(a)*6),p[1],p[2]+Math.sin(a)*9];
      });
      m.tube(path,dir>0?7:6,3,dir>0?'r68978a':'r958863');
    }
  });
  if(m.low){
    m.drum([38,193,161],47,154,5,coral,axle);
    return;
  }
  m.tube([[-274,120,88],[-298,193,102],[-173,221,146],[-45,214,119],
    [142,123,189],[295,113,86],[267,56,62]],12,4,rope);
  for(const [x,y,z,ang,color] of [[-185,219,139,7,coral],[13,186,141,-27,chalk],[168,124,172,-8,red]]){
    m.at([x,y,z],[0,0,ang],()=>{
      if(m.near)m.turn([0,0,0],[[-51,25],[-38,46],[38,43],[51,27]],7,[old,color,pale],axle);
      else m.drum([0,0,0],43,102,6,color,axle);
    });
  }
  if(m.near) {
    m.tube([[216,97,137],[288,44,135],[342,16,90],[351,24,41],[299,83,31]],11,4,rope);
    m.box([-301,98,43],[45,87,138],blue,0,[8,-13,-7]);
    m.stamp([-317.7,90.3,110.5],36,43,ink.tag,paper,[8,-13,-7]);
  }
}

const parts={
  tidewell_crab_pot: crabPot,
  tidewell_net_bundle: netBundle
};

const pack = models(parts);
writeFileSync(new URL("../tidewell.glb",import.meta.url),fieldGLB(pack));

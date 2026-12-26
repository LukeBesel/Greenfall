// Flight-line modifications. All hand-authored for Greenfall. Licence follows the game.
// Run node docs/bakeoff/codex/flight/fittings.mjs, then rebuild with build_shuttle.py.
// Coordinates here are millimetres in the closed, unshifted craft. +Z is forward.
// Keep the metal inside existing slots so there are no new surface submissions.
const fit={};
const xyz=(v,d)=>v.map((x,i)=>x+d[i]);
const grow=(a,k)=>a.map(x=>x*k);
const rad=a=>a*Math.PI/180;
const mid=(a,b)=>grow(xyz(a,b),.5);
const vec=(a,b)=>xyz(a,grow(b,-1));
const dot3=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const cross3=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x];
const norm=a=>grow(a,1/Math.hypot(...a));
const seq=(n,f)=>Array.from({length:n},(_,i)=>f(i));
const zm=(p,r)=>[Math.cos(rad(r))*p[0]-Math.sin(rad(r))*p[1],Math.sin(rad(r))*p[0]+Math.cos(rad(r))*p[1],p[2]];
// A stack of polygonal sections. End loops must be convex. Winding follows
// the first section and is fixed once for the entire shell, even for mirrors.
function loft(part,mat,id,rings,wear=0){
  const n=rings[0].length,k=rings.length;
  if(n<3||k<2||rings.some(r=>r.length!==n))throw Error(id);
  const pts=rings.flat().map(p=>p.map(x=>Math.round(x*100)/100+0));
  const winding=dot3(cross3(vec(pts[1],pts[0]),vec(pts[2],pts[0])),vec(pts[n],pts[0]));
  if(!Number.isFinite(winding)||Math.abs(winding)<.001)throw Error("Degenerate "+id);
  const faces=[];
  const face=(...v)=>faces.push(winding>0?v:v.reverse());
  const l=(k-1)*n;
  for(let i=1;i<n-1;i++){face(0,i+1,i);face(l,l+i,l+i+1)}
  for(let j=0;j<l;j++){
    let m=j%n===n-1?j-n+1:j+1;
    face(j,m,m+n);face(j,m+n,j+n);
  }
  (fit[part]??=[]).push([mat,id,wear,pts,faces]);
}
function oct(x,y,b){
  if(!b)return [[-x,-y],[x,-y],[x,y],[-x,y]];
  b=Math.min(b,x*.72,y*.72);
  return [[-x+b,-y],[x-b,-y],[x,-y+b],[x,y-b],[x-b,y],[-x+b,y],[-x,y-b],[-x,-y+b]];
}
// Rolled pressings. A small cut on the upper lip catches a moving highlight.
function shoe(part,mat,id,size,center,roll=0,bevel=0,wear=0){
  const [x,y,z]=size.map(q=>q/2),c=Math.min(y*.55,bevel*.45,x*.2,z*.2);
  const rows=c>1.6?[[-y,0],[y-c,0],[y,c]]:[[-y,0],[y,0]];
  loft(part,mat,id,rows.map(([h,d])=>oct(x-d,z-d,bevel).map(([a,b])=>xyz(center,zm([a,h,b],roll)))),wear);
}
function roundBar(part,mat,id,a,b,r,sides=8,wear=0){
  const v=norm(vec(b,a)),u=norm(cross3(v,Math.abs(v[0])>.92?[0,1,0]:[1,0,0])),w=cross3(v,u);
  loft(part,mat,id,[a,b].map(p=>seq(sides,i=>xyz(xyz(p,grow(u,r*Math.cos(i*2*Math.PI/sides))),grow(w,r*Math.sin(i*2*Math.PI/sides))))),wear);
}
function station(part,s,point,angle){
  const roll=angle*s;
  return (mat,id,size,[x,y,z],bevel=0,wear=0)=>
    shoe(part,mat,id,size,xyz(point,zm([x*s,y,z],roll)),roll,bevel,wear);
}

// Mk I–II. A field-repaired starboard corner. The brow is bolted to the
// *opening* shell, never to the cockpit sill. Keep the driver's window clear.
const sleeve=[
  [1130,1779,1757,1723],[1280,1767,1742,1707],[1430,1746,1717,1678]
];
loft("canopy_a","steel","overlapped corner",[430,505,580].map((x,j)=>[
  [x,sleeve[0][j+1]-7,1130],[x,sleeve[2][j+1]-7,1430],
  [x,sleeve[2][j+1]+14,1430],[x,sleeve[0][j+1]+14,1130]
]),49);
for(const [z,y] of [[1149,1753],[1410,1720]]){
  shoe("canopy_a","trim","strap foot",[81,21,46],[505,y+15,z],-21,8,102);
  roundBar("canopy_a","steel","bent handle",[505,y+14,z],[505,y+54,z],13,7,52);
}
roundBar("canopy_a","steel","salvage grab",[505,1807,1149],[505,1774,1410],13,8,44);
for(const [x,y,z] of [[449,1771,1157],[561,1728,1157],[449,1745,1400],[561,1694,1400]])
  roundBar("canopy_a","dark","painted rivet",[x,y,z],[x+7,y+19,z],11,6,82);

for(const s of [-1,1]){
  // The Mk I saddle is still two mismatched aircraft heat shields. Mk III
  // replaces them with one sprung, louvred thermal fairing on each shoulder.
  const shoulders=[
    [-2935,1602,1581],[-2795,1648,1628],[-2550,1737,1723],
    [-2395,1753,1740],[-2250,1768,1755]
  ];
  function duct(a,b,z,y1,y2,h,l=0){
    return [[s*a,y1+l,z],[s*b,y2+l,z],[s*b,y2+h*.72,z],
      [s*(b-24),y2+h,z],[s*(a+24),y1+h,z],[s*a,y1+h*.72,z]];
  }
  loft("eng_a","trim","reclaimed backing",shoulders.slice(0,3).map(([z,y,h],i)=>duct(135,312,z+[5,0,-5][i],y,h,26,-10)),98);
  loft("eng_a","steel","bent shield",shoulders.slice(0,3).map(row=>duct(142,305,...row,s<0?47:57,15)),s<0?108:164);
  for(const [y,z] of [[1668,-2875],[1759,-2610]]){
    shoe("eng_a","trim","strap",[185,31,37],[223*s,y,z],-6*s,5,121);
    for(const x of [158,289])
      roundBar("eng_a","steel","dog",[x*s,y-11,z],[x*s,y+26,z],11,6,77);
  }
  loft("eng_b","steel","drawn cowl",shoulders.map((row,i)=>duct(135,312,...row,[60,125,120,75,18][i],-9)),13);
  // Recessed vent mouth and three staggered vanes.
  for(const [j,y] of [1749,1785,1813].entries()){
    const z=-2824+j*66;
    shoe("eng_b","trim","vent mouth",[136,44,47],[223*s,y,z],-6*s,6);
    shoe("eng_b","steel","louvre edge",[129,22,13],[223*s,y+20,z+20],-6*s,3,12);
  }
  // Mk II: carry loads across the gull-wing knuckle. Both plates wrap over
  // the two slopes and ride with the bending extension during the crash.
  const xx=[3245,3390,3510,3550,3660,3760,3800];
  const aft=[970,944,922,915,810,715,676],fore=[979,953,931,924,818,721,682];
  loft("wing_ext","paint","fold strap",xx.map((x,j)=>[
    [s*x,aft[j]-9,-2056],[s*x,fore[j]-9,-1928],[s*x,fore[j]+19,-1928],[s*x,aft[j]+19,-2056]
  ]),35);
  for(const z of [-2052,-1989])
    roundBar("wing_ext","accent","hinge knuckle",[s*3550,936,z],[s*3550,940,z+57],26);
  for(const x of [3300,3415]){
    const y=970-(x-3245)*.18;
    roundBar("wing_ext","accent","quarter turn",[s*x,y+11,-1993],[s*x,y+32,-1993],14,6);
  }
  // Mk III+: cast brow with a dark baffle and fine, light metal leading edge.
  if(s>0){
    const arch=[-394,-262,-137,0,137,262,394];
    const ya=[1760,1784,1794,1797,1794,1784,1760],yb=[1749,1773,1783,1787,1783,1773,1749];
    loft("canopy_b","trim","visor",arch.map((x,i)=>[
      [x,ya[i]-7,1399],[x,yb[i]-7,1461],[x,yb[i]+20,1461],
      [x,yb[i]+27,1446],[x,ya[i]+12,1399]
    ]));
    loft("canopy_b","steel","visor seam",arch.map((x,i)=>[
      [x*1.012,yb[i]+10,1447],[x*1.012,yb[i]+10,1463],[x*1.012,yb[i]+26,1463],[x*1.012,yb[i]+28,1447]
    ]));
  }
  shoe("canopy_b","panel","release",[56,44,96],[s*390,1762,1430],s*-12,8);
  // Mk IV sealed carrier: rail and safety catches on the outside facet,
  // below the main spar. Keep the story fuel tank free on top of the wing.
  const rl=-51.428571*s,N=zm([0,191,0],rl);
  const latch=station("pods",s,xyz([s*2620,740,-750],N),-51.428571);
  latch("trim","undercut rail",[66,18,510],[0,0,0],6);
  latch("steel","rail key",[22,10,314],[0,10,0],3);
  for(const z of [-180,180]){
    latch("steel","bayonet catch",[48,20,67],[0,17,z],7);
    latch("trim","lock pin",[24,13,21],[0,29,z],4);
  }
}

// Mk V: paired heat exchangers for the longer pressure section. The ends
// are keyed by paint. Short canted hinges carry the extra stabilisers.
// Mk VI: bridge the moving surfaces and lock the fold ring between fins.
// Mk VII: give the germination vault a protected, slotted inspection rail.
for(const s of [-1,1]){
  let A=station("hull_mid",s,[602*s,1747,1125],-24);
  A("panel","jacket",[204,50,1490],[0,10,0],18,11);
  A("dark","return throat",[150,16,1110],[0,41,0],5);
  for(const z of [-450,-270,-90,90,270,450])A("steel","exchanger vane",[120,18,58],[0,56,z],6,9);
  A("accent","inlet lock",[166,22,108],[0,43,637],7);
  A("paint","rear shoe",[166,22,108],[0,43,-637],7);
  A=station("fins",s,[620*s,1700,0],-32);
  A("accent","hinge",[47,595,84],[39,493,-2660],9);
  for(const y of [278,695])A("paint","knuckle",[63,89,200],[44,y,-2620],16);
  A=station("wing_big",s,[0,0,0],0);
  A("panel","inner ram base",[166,51,200],[3920,971,-1915],12);
  A("panel","inner ram end",[156,63,128],[3920,968,-2440],11);
  A("paint","inner ram",[177,18,703],[3920,1000,-2160],7);
  A("accent","inner tab",[182,32,91],[3920,998,-2433],6);
  A("panel","outer ram",[147,121,369],[5110,904,-2322],17);
  A("paint","outer cover",[115,22,305],[5110,971,-2322],6);
  A("accent","outer tab",[131,30,80],[5110,979,-2406],7);
  const t=rad(66),slope=Math.atan2(840*Math.cos(t),1400*Math.sin(t))*180/Math.PI;
  A=station("ring",s,[1400*Math.cos(t)*s,1300+840*Math.sin(t),-1975],-slope);
  A("steel","collar",[238,122,202],[0,41,0],22,8);
  A("trim","clasp",[126,64,205],[0,84,0],12);
  A("panel","lock",[66,62,210],[0,96,0],10);
  A=station("vault",s,[0,0,0],0);
  for(const z of [775,1425]){
    A("panel","standoff",[56,138,535],[397,1967,z],12);
    A("steel","guard",[54,32,537],[397,2047,z],9);
    A("vault","seed monitor",[14,46,390],[422,1970,z],5);
    for(const d of [-117,117])A("steel","divider",[18,105,31],[421,1973,z+d],5);
  }
}

// Readable at walking distance: a visibly re-skinned cockpit roof gives way
// to a clear roof and two swept instrument pods at Mk III. Runners and handles
// stay on the roof when the canopy opens.
const roof=[
  [-404,1786,1749],[-282,1808,1773],[-133,1818,1785],
  [0,1822,1789],[154,1818,1785],[268,1809,1775]
];
loft("canopy_a","trim","replacement seal",roof.map(([x,a,b])=>[
  [x,a-9,1110],[x,b-9,1450],[x,b+13,1450],[x,a+13,1110]
]),126);
loft("canopy_a","steel","recovered roof",roof.map(([x,a,b])=>[
  [x*.97,a+6,1123],[x*.97,b+8,1438],[x*.97,b+25,1438],[x*.97,a+23,1123]
]),57);
for(const [x,a,b] of roof)for(const [z,y] of [[1152,a+19],[1410,b+27]])
  roundBar("canopy_a","dark","flush fastener",[x*.91,y-8,z],[x*.91,y+10,z],12,6,94);
for(const [x,y] of [[-202,1819],[-83,1826],[36,1827],[155,1824]]){
  loft("canopy_a","steel","pressed rib",[[1180,14,0],[1220,22,13],[1340,22,0],[1380,14,-19]].map(([z,w,d])=>[
    [x-w,y+d-11,z],[x+w,y+d-11,z],[x+w*.5,y+d+14,z],[x-w*.5,y+d+14,z]
  ]),38);
}
for(const s of [-1,1]){
  // A swept upper blade over the original drooped section. Entirely
  // outboard of the story repair skin; it never straddles the wreck hinge.
  const sections=[[-2110,662,986,3811],[-1830,677,933,3816],
                  [-1540,685,811,3818],[-1190,678,723,3816]];
  loft("wing_ext","paint","tip fence",sections.map(([z,y,h,x])=>[
    [s*3785,y-20,z],[s*3825,y-29,z],[s*(x+17),h,z],[s*(x-17),h,z]
  ]),22);
  loft("wing_ext","accent","tip cap",sections.map(([z,y,h,x])=>[
    [s*(x-21),h-41,z-3],[s*(x+21),h-41,z-3],[s*(x+18),h+8,z-3],[s*(x-18),h+8,z-3]
  ]),19);
  const cheek=[[1100,1782,1720,44],[1200,1777,1712,84],[1300,1767,1697,74],[1334,1763,1691,39]];
  loft("canopy_b","panel","sensor fairing",cheek.map(([z,a,b,r])=>[
    [s*432,a-14,z],[s*590,b-8,z],[s*568,b+r,z],[s*483,a+r-26,z],[s*447,a+r-29,z]
  ]));
  const cover=station("canopy_b",s,[508*s,1815,1202],-22);
  cover("steel","array bezel",[99,25,104],[0,0,0],10,7);
  cover("dark","sensor slot",[50,17,73],[0,13,0],5);
  // Protective ribbed transport boots. Two stepped bands make the upgraded
  // carriers read clearly below the wing, even from the front quarter.
  function sleeve(material,id,profile,wear=0){
    // Roll a single closed shell, sinking its ends into the barrel.
    const ring=(z,r)=>seq(14,j=>[s*(2620+r*Math.cos(j*Math.PI/7)),740+r*Math.sin(j*Math.PI/7),z]);
    loft("pods",material,id,profile.map(([z,r])=>ring(z,r)),wear);
  }
  sleeve("steel","forward boot",[[-395,184],[-363,215],[-252,212],[-223,179]],24);
  sleeve("trim","shoulder seal",[[-327,211],[-316,220],[-283,217],[-273,208]],12);
  sleeve("steel","aft lock",[[-1290,163],[-1240,195],[-1140,203],[-1123,183]],31);
}

const packed="{\n"+Object.entries(fit).map(([name,parts])=>
  JSON.stringify(name)+":[\n"+parts.map(row=>JSON.stringify(row)).join(",\n")+"\n]"
).join(",\n")+"\n}\n";
export {fit,packed};
import {writeFileSync} from "node:fs";
import {pathToFileURL} from "node:url";
if(process.argv[1] && pathToFileURL(process.argv[1]).href===import.meta.url){
  writeFileSync(new URL("../../../../art/models/shuttle/flight_fittings.json",import.meta.url),packed);
}

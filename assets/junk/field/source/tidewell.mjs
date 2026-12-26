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
    m.box([-301,98,75],[45,87,138],blue,0,[8,-13,-7]);
    m.stamp([-317.7,90.3,142.5],36,43,ink.tag,paper,[8,-13,-7]);
  }
}

function channelBuoy(m) {
  // The two rubber fenders carry the weight when the buoy is rolled
  // ashore. A broken beacon cage leans over the salt-clouded amber lens.
  const amber="ac77731";
  if(m.far){
    m.turn([0,0,0],[[0,132],[106,225],[243,225],[378,225],[473,87],[580,73],[669,60]],6,
      [iron,red,chalk,coral,steel,amber],[],amber);
    return;
  }
  const profile=m.mid?
    [[0,108],[46,126],[97,205],[127,217],[200,217],[290,217],[371,217],[409,196],[486,95],[502,90]]:
    [[0,126],[103,224],[203,224],[284,224],[379,224],[471,84],[509,85]];
  m.turn([0,0,0],profile,m.choose(6,8,10,12),
    m.mid?[iron,steel,rust,coral,chalk,red,rust,coral,salt]:[iron,coral,chalk,red,coral,steel]);
  const n=m.near?12:8;
  if(m.mid) {
    for(const y of [136,356])m.drum([0,y,0],231,28,n,tire);
    m.turn([0,499,0],[[0,82],[25,92],[39,82],[54,48]],8,[dark,steel,green]);
    m.turn([0,549,0],[[0,45],[57,49],[69,39]],8,[amber,"ac4a162"]);
    m.drum([0,625,0],57,16,7,rust);
  } else {
    m.drum([0,533,0],82,57,6,dark);
    m.drum([0,594,0],51,83,6,amber);
  }
  // The intact hoop holds the navigation light above the splash collar.
  m.tube([[-76,509,0],[-81,611,0],[-44,675,0],[43,674,0],[79,609,0],[78,503,0]],
    14,m.mid?4:3,steel);
  if(!m.mid) {
    m.stamp([79.6,235,192.2],108,54,ink.tag,chalk,[0,22.5,0]);
    return;
  }
  m.tube([[0,502,-81],[-26,616,-88],[-51,659,-27],[-52,661,61],[17,636,115]],11,4,iron);
  m.box([0,238,213],[139,61,19],blue,0,[0,0,-3]);
  m.stamp([0,238,224],122,48,ink.tag,chalk,[0,0,-3]);
  if(m.near) {
    for(let i=0;i<4;i++)m.at([0,0,0],[0,90*i+12,0],()=>{
      m.drum([119,451,0],14,33,6,zinc,[0,0,-35]);
      m.box([166,423,0],[46,19,32],steel,0,[0,0,-37]);
    });
    m.box([0,238,-211],[77,66,25],yellow);
    m.stamp([0,238,-225],61,57,ink.caution,yellow,[0,180,0]);
  }
}

function hullPort(m) {
  // A sheared-off hull strake from a cabin launch. Smoked safety glass
  // remains in the bronze frame. Both broken frames rest on the ground.
  const hull=[[-433,-178],[-299,-276],[243,-263],[399,-63],[351,219],[-244,274],[-401,179]];
  if(m.far) {
    m.plate([0,36,0],hull,72,blue,top);
    m.turn([-55,70,0],[[0,179],[59,180],[71,129]],9,[rust,bronze],[],bottle);
    return;
  }
  m.plate([0,47,0],hull,22,blue,top);
  for(const s of pair){
    m.box([s*242,22,0],[55,44,497],iron,0,[0,s*4,0]);
    if(m.mid) {
      m.box([s*251,59,0],[38,15,471],steel,0,[0,s*4,0]);
      for(let i=0;i<5;i++) {
        if(m.near && (i===2 || (s>0 && i===3))) continue;
        const z=-204+i*102;
        m.stamp([s*(251+z*.07),68,z],23,23,ink.bolt,zinc,top);
      }
    }
  }
  m.plate([0,60,0],[[-351,-224],[-297,-277],[238,-264],[275,-221]],11,chalk,top);
  const center=[-55,54,0];
  if(m.low) {
    m.turn(center,[[0,181],[54,182],[70,145],[52,110]],11,[iron,bronze,zinc],[],bottle);
    m.stamp([182,60,39],73,111,ink.tag,chalk,top);
    return;
  }
  // The proud dog hinges sit outside the retaining ring.
  m.turn(center,[[0,176],[12,187],[26,184],[29,153],[61,153],[72,134],[72,121],[52,109]],
    m.near?15:12,[iron,green,bronze,iron,bronze,zinc,dark],[],bottle);
  for(const [i,[x,z]] of ring(12,(x,z)=>[168*x-55,168*z]).entries()){
    if(i===0 || i===5 || i===7)continue; // Behind the hinge or hasp
    m.stamp([x,83,z],18,18,ink.bolt,steel,top);
  }
  for(const s of pair){
    m.box([-214,91,s*67],[61,36,52],bronze);
    m.drum([-212,117,s*67],21,78,7,steel,front,bronze);
  }
  m.box([106,89,0],[91,29,57],iron,7);
  m.drum([128,104,0],18,53,6,bronze);
  m.box([156,128,0],[91,16,31],chalk,0,[0,-9,0]);
  m.stamp([188,60,107],67,89,ink.tag,chalk,top);
  if(m.near) {
    // A twisted edge of the hull and two snapped plate tabs.
    m.plate([356,56,-4],[[-36,-142],[62,-186],[47,94],[-24,160]],22,green,[-90,-4,38]);
    m.plate([-361,61,23],[[-123,-12],[64,-13],[68,15],[-69,67]],143,blue,[-4,0,-9]);
    m.plate([286,58,113],[[-57,4],[15,-5],[82,38],[28,55]],88,rust,[-5,-5,0]);
    const splits=[[-5,29,-60,17],[-60,17,-85,-18],[-85,-18,-154,-39],
      [-60,17,-85,64],[-5,29,17,77],[-5,29,14,-18]];
    for(const [i,[x,z,u,v]] of splits.entries()){
      const y=106+i*.38;
      m.beam([x,y,z],[u,y,v],i===3?2:3,5,i%2?salt:old);
    }
    m.drum([-5,107,29],7,6,6,dark);
    for(const s of pair)m.drum([s*251,72,0],14,26,7,steel);
    for(const s of pair)m.box([s*152,27,-145],[152,24,31],rust,0,[0,11*s,0]);
  }
}

function mooringLine(m) {
  // A braided hawser, two iron ties and a parted eye. The bottom lay
  // sits level. The upper turns compress against it and spill sideways.
  if(m.far){
    m.turn([0,0,0],[[0,236],[118,242],[145,134],[42,118]],8,[rope,wood,tar],[],dark);
    m.box([-70,95,218],[290,72,114],tar,0,[0,0,24]);
    return;
  }
  if(m.low) {
    for (let j=0;j<2;j++)m.tube(ring(10,(x,z)=>[257*x,37+j*62,184*z]),51,3,j?rope:wood,true);
    m.box([-221,67,65],[117,142,98],tire,0,[0,28,0]);
    m.box([85,55,166],[56,131,119],blue,0,[0,21,0]);
    m.beam([226,97,-57],[328,31,-188],54,66,rope);
    return;
  }
  const n=m.near?14:12;
  const turns=each(3*n+1,i=>{
    const a=2*Math.PI*i/n,t=i/n;
    const wobble=Math.sin(3*a+.7*t)*14;
    return [(236+wobble+11*t)*Math.cos(a)-14*t,32+Math.max(0,t-.72)*53,(171+wobble+3*t)*Math.sin(a)+8*t];
  });
  turns.push([280,138,83],[338,76,66],[360,33,-4],[344,31,-94],[302,30,-158]);
  // Tanned fibres, rubbed bare on the bends. Interrupt the smooth outer
  // spiral with the returning end and a dark strip of the steel thimble.
  const start=m.p.length,section=m.near?5:4;
  m.tube(turns,34,section,"r9f825f");
  for(let i=0;i<turns.length-1;i++)for(let j=0;j<section;j++) {
    const v=start+4*(i*section+j);
    const tone=1+.078*Math.sin((j*2+i)*2.5);
    for(let k=0;k<4;k++)m.color[v+k]=m.color[v+k].map((n,c)=>c===3?n:Math.round(n*tone));
  }
  m.tube([[131,119,144],[63,113,64],[-54,98,-4],[-142,61,-23],[-200,71,-86]],26,4,"r896f54");
  m.box([68,87,184],[77,167,104],blue,10,[0,13,0]);
  m.stamp([68,172,184],54,61,ink.tag,paper,[-90,13,0]);
  m.box([-247,65,0],[94,130,79],tire);
  if(!m.near)return;
  m.box([-249,142,0],[97,32,52],steel);
  m.stamp([-249,159,0],37,37,ink.bolt,zinc,top);
  m.tube([[335,32,-113],[293,30,-171]],38,7,tire);
  for(let i=0;i<3;i++){
    const x=288+i*11;
    m.tube([[x,29,-161],[x-23,21,-191],[x-59+i*18,14,-210-i*17]],13,4,i===2?wood:rope);
  }
  m.tube([[93,53,-151],[85,59,-203],[68,157,-198],
    [60,190,-85],[52,75,-80],[73,55,-156]],17,4,tire);
}

function fishBox(m) {
  // A fish auction crate with a torn wax-paper liner. One end handle
  // pulled out. Broken slats have fallen onto the salt crust inside.
  const aqua="p397971",ice="gabc3bd";
  if(m.far){
    m.shell([0,0,0],[[0,689,404,0],[235,748,449,0],[264,765,462,0]],
      [aqua,chalk],[],salt);
    for(const s of pair)m.box([s*281,137,0],[41,265,482],blue);
    m.box([28,277,58],[706,37,112],ash,0,[2,-9,3]);
    return;
  }
  const c=m.mid?16:0;
  m.shell([0,0,0],[[7,693,418,c],[27,693,418,c],[218,725,433,c],
    [223,764,465,c],[258,762,461,c],[259,696,395,c],[201,674,384,c]],
    [blue,aqua,old,chalk,pale,net],[],salt);
  for(const s of pair) {
    m.box([s*278,26,0],[69,52,448],blue);
    m.box([s*359,168,0],[25,65,195],dark);
    m.box([s*368,198,0],[41,27,221],blue);
    if(m.mid){
      for(let i=0;i<3;i++){
        const y=i*53+69;
        m.box([0,y,s*(214+i*2)],[678,33,14],i===1?green:blue);
      }
      for(const side of pair){
        m.box([s*297,131,side*222],[42,220,23],aqua,0,[0,0,-s*3]);
        m.box([s*360,108,side*158],[33,194,44],green,0,[0,0,-s*4]);
      }
      m.box([-21,124,s*229],[203,93,16],paper,0,[0,0,s*4]);
      m.stamp([-21,124,s*238],177,71,ink.tag,paper,[0,s>0?0:180,s*4]);
    } else {
      m.box([0,124,s*214],[205,97,15],blue);
      m.stamp([0,124,s*223],187,81,ink.tag,paper,[0,s>0?0:180,0]);
    }
  }
  // A slat wedged diagonally in the facing rim still props up its neighbour.
  m.box([-1,m.low?232:247,31],[658,31,94],pine,0,[-3,-12,5]);
  if(m.low)return;
  m.box([-92,234,8],[364,26,162],paper,0,[7,39,1]);
  for(let i=0;i<(m.near?6:3);i++){
    const [x,z,h]=[[-239,91,80],[176,-93,66],[268,14,57],[21,-120,81],[-196,-98,93],[101,83,86]][i];
    m.turn([x,186,z],[[0,71],[h*.59,79],[h,48]],5,i%2?salt:ice,[i-5,41*i,7-i*4]);
  }
  if(!m.near)return;
  for(const s of pair){
    m.tube([[s*372,163,-76],[s*402,145,-55],[s*421,s>0?96:149,41],
      [s*373,s>0?149:167,79]],10,4,rope);
    for (const side of pair)for (const y of [64,196]){
      m.stamp([s*(297+(.052*(y-131))),y,side*235],23,23,ink.bolt,steel,[0,side>0?0:180,0]);
    }
  }
  m.box([131,282,12],[419,24,74],oak,0,[7,28,-4]);
  m.box([-236,259,-115],[144,51,93],red,13,[9,21,-3]);
  m.box([-222,169,225],[83,49,18],chalk);
  m.stamp([-222,169,235],64,35,ink.caution,paper);
}

function skegProp(m) {
  // Scuffed nickel bronze, bent vanes and a sheared taper pin. Twist
  // diminishes toward each tip, where the leading edge wore bright.
  const patina="p537567",casting="c946c45",edge="cb58952";
  if(m.far) {
    m.turn([0,0,0],[[0,81],[116,81],[179,45]],6,[iron,bronze]);
    for(let i=0;i<3;i++)m.at([0,86,0],[0,90*i+15,0],()=>{
      m.plate([0,0,0],[[46,-27],[185,-69],[277,-13],[214,78],[124,46]],31,casting,[-73,0,0]);
    });
    return;
  }
  const sections=m.mid?[[0,84],[16,89],[28,72],[129,68],[145,57],[155,42],[148,26]]:
    [[0,82],[32,78],[117,71],[153,45]];
  m.turn([0,0,0],sections,m.choose(6,6,9,12),m.mid?[rust,iron,casting,bronze,edge,steel]:
    [iron,bronze,casting],[],dark);
  for(let i=0;i<4;i++)m.at([0,83,0],[0,90*i+15,0],()=>{
    const torn=i===3;
    if(m.low) {
      m.plate([0,0,0],torn?[[49,-28],[118,-39],[135,26],[66,38]]:
        [[44,-26],[170,-74],[249,-67],[276,-16],[226,62],[136,72]],29,
        i===1?patina:casting,[-73,0,0]);
      return;
    }
    const vane=torn?[[41,36,19,0,28],[83,49,14,1,26],[117,43,8,-5,40]]:
      [[44,37,23,0,36],[92,51,17,-8,31],[153,82,13,-4,24],[221,92,10,21,18],
        [257,57,8,48,i===0?35:14],[269,20,4,57,12]];
    m.at([0,0,0],axle,()=>{
      const layers=vane.map(([r,w,t,z,angle])=>ring(m.near?8:6,(a,b)=>
        spin([a*t,r,b*w],[0,angle,0]).map((v,k)=>k===2?v+z:v)));
      const skin=i===1?patina:casting;
      m.loft(layers,torn?[casting,patina]:[patina,skin,skin,bronze,edge],edge,.53);
    });
  });
  if(m.low) {
    m.drum([0,161,0],24,37,6,steel);
    return;
  }
  m.drum([0,160,0],26,51,7,iron);
  m.drum([0,172,0],38,28,6,steel,[],zinc);
  m.stamp([0,187,0],41,41,ink.bolt,iron,top);
  if(m.near){
    for(const [x,z] of ring(5,(x,z)=>[48*x,48*z])){
      m.drum([x,154,z],8,17,5,iron);
    }
    m.tube([[43,46,-42],[78,50,-80],[113,89,-83],[109,129,-67],[69,136,-45],[42,96,-29]],
      6,4,rope);
  }
}

function lineTub(m) {
  // Tapered longline basket with a chalk band, one split grip, two
  // corks and a leader spilling down the side. Black tar on the foot.
  const ember="pb85930", lip="pf2a453";
  if (m.far) {
    m.turn([0,0,0],[[0,185],[315,235],[359,247]],8,[ember,lip],[],net);
    for (const s of pair) m.box([s*225,303,0],[87,61,134],tire);
    return;
  }
  const n=m.choose(0,8,12,14);
  if (m.low) {
    m.turn([0,0,0],[[0,183],[259,220],[294,225],[331,229],[336,245],
      [363,243],[365,216],[320,208]],n,[ember,chalk,ember,red,lip,lip,ember],[],net);
    for(const s of pair)m.box([s*235,309,0],[87,65,154],tire);
    m.tube([[104,306,38],[157,393,125],[181,378,201],[172,204,212]],14,3,rope);
    m.drum([-61,335,55],63,114,5,yellow,[47,-21,64],red);
    m.drum([-85,330,-87],51,143,5,sun,axle);
    return;
  }
  m.turn([0,0,0],[[0,178],[20,184],[31,178],[257,220],[294,227],[332,233],
    [335,247],[361,245],[363,222],[313,211]],
    n,[tar,red,ember,chalk,ember,red,lip,sun,red],[],net);
  for(const s of pair) {
    m.box([s*224,300,0],[37,65,171],red);
    m.box([s*240,302,0],[18,41,143],dark);
    m.box([s*246,328,0],[61,25,163],tire,0,[s<0?8:0,0,0]);
  }
  // A turn and a half of green tarred line. Keep a short end attached
  // where it crosses the lip and meets the weathered rope.
  const turns=each(m.near?16:11,i=>{
    const a=2*Math.PI*i/(m.near?10:7),r=182-6*i;
    return [Math.cos(a)*r,310+i*1.7,Math.sin(a)*r];
  });
  m.tube(turns,27,m.near?4:3,web);
  m.tube([[66,336,28],[126,367,103],[168,386,155],[182,369,199],[175,196,200],
    [132,102,194]],13,4,rope);
  m.drum([-58,344,55],52,128,6,yellow,[18,19,65],red);
  m.drum([-82,339,-84],42,135,5,sun,[9,-16,79],tar);
  if(!m.near)return;
  m.tube([[176,187,198],[137,139,211],[79,136,237],[54,191,228],
    [42,345,258],[26,391,202],[18,328,154]],10,4,rope);
  m.drum([134,109,196],22,58,5,iron,[20,8,-24],zinc);
  m.box([-14,171,201],[135,93,22],paper,0,[10,0,-4]);
  m.stamp([-14,169,213],117,78,ink.tag,paper,[10,0,-4]);
  m.drum([13,353,8],28,118,5,chalk,[7,-12,58],red);
  for (const s of pair) for(const k of pair)
    m.box([s*244,302,k*79],[46,62,20],ember);
}

function bowSection(m) {
  // The first frames of a clinker-built skiff, split just aft of the
  // foredeck. Strakes lap from the outside. The starboard gunwale is short.
  const hull="p366877",rail="pddd2b4";
  const wedge=(y,a,b,f,w)=>[[a,y,-f],[b,y,-w],[b,y,w],[a,y,f]];
  if(m.far) {
    m.loft([wedge(0,-236,289,17,134),wedge(105,-310,315,19,238),
      wedge(282,-448,327,36,329),wedge(321,-469,339,39,334)],[red,hull,rail],oak);
    m.box([61,321,0],[88,46,514],pine);
    m.box([-305,346,0],[96,79,48],iron);
    return;
  }
  m.loft([wedge(0,-224,291,28,157),wedge(47,-276,298,31,192),
    wedge(86,-307,301,33,208)],[oak,red],ash);
  // A plank interpolates from the stem to a different break on each row.
  const strake=(s,y,a,b,f,w,h,dx,dz,t,color)=>{
    const row=(u)=>{
      const x=a+u*dx, z=s*(f+dz*u), end=s*(w+dz*u);
      return [[x,y+u*h,z-t],[b,y+u*h,end-t],[b,y+u*h,end+t],[x,y+u*h,z+t]];
    };
    m.loft([row(0),row(1)],color,undefined,.32);
  };
  for(const s of pair) {
    strake(s,43,-269,318,24,186,76,-57,32,23,red);
    strake(s,105,-314,379,27,229,79,-55,37,21,hull);
    strake(s,170,-368,s===1?228:308,31,s===1?247:269,77,-51,38,22,blue);
    strake(s,234,-419,s===1?303:415,29,s===1?304:345,64,-39,28,20,hull);
    strake(s,287,-455,s===1?287:367,33,s===1?319:354,39,-17,12,27,rail);
  }
  m.loft([wedge(295,-451,-84,39,171),wedge(324,-462,-82,42,175)],pine,wood);
  m.beam([-232,31,0],[-477,349,0],66,56,oak);
  m.box([-294,344,0],[68,46,39],iron);
  m.box([-297,371,0],[132,21,47],steel);
  if(m.low) {
    m.box([94,233,12],[136,34,487],pine,0,[4,-2,0]);
    for(const s of pair)m.beam([92,73,s*118],[92,291,s*244],44,41,pine);
    return;
  }
  for (const s of pair) {
    // Ribs, thwart brackets and a weather-beaten white sheer stripe.
    m.beam([92,73,s*118],[92,291,s*244],44,41,pine);
    m.beam([-123,74,s*71],[-123,299,s*164],42,37,oak);
    m.beam([255,72,s*144],[244,209,s*267],48,38,ash);
    strake(s,198,-367,178,72,s===1?269:266,16,-7,8,9,pale);
  }
  for (let i=-1;i<2;i++) {
    m.box([142,88+i*3,86*i],[i===0?513:441,19,74],i===0?pine:wood,0,[0,-i*6,0]);
  }
  m.box([94,233,12],[136,34,487],pine,0,[4,-2,0]);
  m.stamp([94,251,13],93,317,ink.wood,wood,[-86,-2,0]);
  m.box([-156,322,0],[38,24,294],ash);
  m.tube([[-316,347,-10],[-238,354,-43],[-180,362,-11],[-129,352,51],
    [-42,313,69],[28,223,74]],17,4,rope);
  if(!m.near)return;
  m.box([319,145,232],[239,41,28],wood,0,[0,-22,6]);
  m.box([263,226,-274],[213,25,34],ash,0,[0,16,17]);
  m.box([372,123,57],[199,26,48],pine,0,[0,-23,8]);
  m.tube([[-310,340,0],[-347,344,32],[-331,346,53],[-265,342,44],
    [-241,351,16],[-256,356,-27],[-327,352,-32]],14,5,rope,true);
  for(const s of pair) {
    m.stamp([-156,335,124*s],21,21,ink.bolt,iron,top);
    const spread=s===1?218:-221;
    m.stamp([-12,327,spread],139,31,ink.caution,rail,[-90,-s*21,0]);
    for (const x of [61,126]) {
      const z=208*s;
      m.drum([x,250-z*.07,z],9,25,6,steel,[4,0,0],iron);
    }
  }
  m.box([-8,131,22],[51,46,171],blue,0,[17,-18,4]);
}

const parts={
  tidewell_crab_pot: crabPot,
  tidewell_net_bundle: netBundle,
  tidewell_channel_buoy: channelBuoy,
  tidewell_hull_port: hullPort,
  tidewell_mooring_line: mooringLine,
  tidewell_fish_box: fishBox,
  tidewell_skeg_prop: skegProp,
  tidewell_line_tub: lineTub,
  tidewell_bow_section: bowSection
};

const pack = models(parts);
writeFileSync(new URL("../tidewell.glb",import.meta.url),fieldGLB(pack));

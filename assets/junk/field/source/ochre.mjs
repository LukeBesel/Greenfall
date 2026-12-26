import { writeFileSync } from "node:fs";
import { each, fieldGLB, ink, models, ring, spin } from "./field_kit.mjs";

// Ochre Pit, service side of the haul road. Dimensions in millimetres.
// A common fleet of yellow machines has been kept running with faded
// blue-green replacements, bare repairs and parts from other trucks.
const paint="pc38736", sun="pdca23e", yellow="pe6af48", faded="paf7636";
const teal="p336965", blue="p365263", white="pddd3b3", red="pa2452b";
const iron="m393d3c", track="m252a2b", steel="m666767", tin="m949189", worn="mb2a786";
const rust="m85472d", brass="cb7804d", copper="cad5a32", sand="r856346";
const tire="r242625", pitch="r141b1e", wrap="r543936", rubber="r343534";
const plank="w9e6739", split="wcb9a61", timber="w66432e", kraft="rb29161";
const mineral="r51514a", ore="r80503c", oxide="r4f7670", stone="r635549";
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
      m.box([s*329,182,0],[249,31,119],steel,0,[0,0,s*66]);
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
    if(m.mid || s>0) {
      if(m.mid) m.box([0,68,s*174],[568,57,33],rust,0,[12*s,0,0]);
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

function haulReel(m) {
  // Mine power reel. Remnants of two refits, one copper, one rubber.
  // One end kinks over the flange and comes to rest in the dust.
  if(m.far) {
    m.turn([0,320,0],[[-217,320],[-164,320],[-164,229],[164,229],[164,320],[217,320]],6,
      [timber,plank,tire,plank,timber],[90,0,30],plank);
    m.beam([176,421,9],[532,11,357],39,41,tire);
    return;
  }
  const n=m.choose(7,8,10,12),hub=m.choose(5,6,8,10);
  m.drum([0,320,0],211,354,n,tire,front);
  for(const side of pair){
    m.at([0,320,side*163],[0,side<0?180:0,0],()=>{
      m.turn([0,0,0],m.mid?[[0,312],[12,320],[47,320],[53,298]]:[[0,320],[51,320]],
        n,m.mid?[timber,iron,worn]:timber,[90,0,n===10?18:0],plank);
      const key=side<0?rust:teal;
      m.turn([0,0,0],m.mid?[[48,104],[68,100],[68,47],[57,42]]:[[42,106],[64,106]],hub,
        m.mid?[iron,key,tin]:steel,front,pitch);
      if(m.mid) {
        for (const [x,y] of ring(6,(x,y)=>[x*231,y*231]))m.stamp([x,y,54],33,33,ink.bolt,tin);
        for(const s of pair) m.box([s*156,0,54],[37,426,17],timber,0,[0,0,2]);
        m.stamp([0,175,55],155,74,side<0?ink.caution:ink.tag,kraft,[0,0,-9]);
      }
      if(m.low && side>0) {
        for(const s of pair) m.box([s*156,0,55],[39,426,15],timber,0,[0,0,2]);
        m.stamp([0,175,53],155,74,ink.tag,kraft,[0,0,-9]);
        m.stamp([0,-160,53],155,49,ink.caution,yellow,[0,0,-8]);
        m.stamp([0,0,66],111,111,ink.bolt,teal);
      }
      if(m.near && side>0) {
        m.box([10,-160,55],[168,63,19],teal,0,[0,0,-12]);
        m.stamp([10,-160,66],139,43,ink.caution,yellow,[0,0,-12]);
        for(let i=0;i<4;i++) {
          const r=Math.PI*(i+.5)*.5;
          m.stamp([73*Math.cos(r),73*Math.sin(r),70],29,29,ink.bolt,tin);
        }
      }
    });
  }
  if(m.mid){
    for(let i=0;i<(m.near?3:2);i++){
      const z=m.near?-109+109*i:-76+151*i;
      m.drum([0,320,z],220+i*4,55,10,(i%3)?wrap:copper,front);
    }
  }
  const cable=[[42,528,110],[185,450,100],[232,302,72],[259,162,42],
    [303,52,65],[377,17,103],[420,21,171],[439,26,273],[500,16,339]];
  m.tube(m.low?[[172,363,90],[305,28,67],[492,27,333]]:m.near?cable:cable.filter((v,i)=>i%2===0),m.mid?18:23,m.near?5:3,tire);
  if(m.near) m.tube([[486,17,326],[518,16,359],[544,21,367]],11,4,copper);
}

function tricone(m) {
  // The pin sits in the dirt. Three angled journals carry the cutters.
  // The front roller lost its last button and shows a dark socket.
  if(m.far) {
    m.turn([0,0,0],[[0,88],[119,92],[133,174],[221,179]],6,[iron,steel,teal]);
    for(const [x,z] of ring(3,(x,z)=>[104*x,104*z]))
      m.turn([x,212,z],[[0,85],[122,64]],4,iron,[],worn);
    return;
  }
  const band=m.mid?[[0,79],[87,84],[87,95],[105,95],[115,164],[148,170],[163,170],[226,160]]:
    [[0,83],[103,85],[118,163],[152,165],[227,166]];
  m.turn([0,0,0],band,m.choose(6,6,8,9),m.mid?[iron,tin,rust,iron,teal,sun,teal]:[steel,iron,faded,teal],[],track);
  if(m.near) {
    for(let i=0;i<3;i++)m.drum([0,19+22*i,0],89,10,8,steel);
  }
  for(let i=0;i<3;i++)m.at([0,0,0],[0,i*120-22,0],()=>{
    m.plate([0,0,0],[[97,165],[163,157],[199,244],[168,293],[129,281],[95,216]],
      m.mid?90:110,i===2?rust:teal);
    if(m.low) m.stamp([151,224,56],28,35,ink.bolt,tin);
    const crown=m.mid?[[0,65],[19,75],[68,54],[97,34]]:[[0,72],[95,45]];
    m.at([101,212,0],[0,0,11],()=>{
      m.turn([0,0,0],crown,m.mid?7:5,m.mid?[track,steel,iron]:iron,[],tin);
      if(m.mid) {
        for(let tooth=0;tooth<(m.near?4:3);tooth++){
          const a=360*tooth/(m.near?4:3)+i*22;
          m.at([0,0,0],[0,a,0],()=>{
            m.box([49,74,0],[32,35,29],tooth%2?worn:tin,0,[0,0,-23]);
          });
        }
        m.drum([0,99,0],22,i===1?7:29,5,i===1?pitch:worn);
      }
    });
    if(m.near) {
      m.drum([182,235,0],24,41,6,iron,axle,tin);
      m.stamp([204,235,0],28,28,ink.bolt,tin,[0,90,0]);
    }
  });
}

function pitHelmet(m) {
  // A reinforced hard hat, wide shade brim with an asymmetric peak.
  // A dead inspection lamp clips onto the elastic with the cable still attached.
  const n=m.choose(6,8,12,14);
  const sections=m.mid?[[1,124,153,21],[8,129,158,21],[14,115,134,0],[52,110,131,-6],
    [97,97,108,-13],[133,61,71,-18],[144,29,40,-20]]:
    [[0,129,161,21],[12,125,150,17],[23,109,125,0],[103,87,98,-16],[144,41,50,-20]];
  const rows=sections.map(([h,w,d,z])=>ring(n,(x,s)=>[w*x,h,z+d*s]));
  m.loft(rows,m.mid?[paint,yellow,sun,yellow,sun,paint]:[paint,yellow,sun,yellow],sun,.38,true);
  if(m.far) {
    m.box([0,59,121],[64,54,65],iron);
    m.box([0,59,151],[41,41,21],white);
    return;
  }
  m.loft([[29,117,135],[61,114,133]].map(([y,x,z])=>ring(n,(a,b)=>[a*x,y,b*z-5])),tire,tire,.12,true);
  m.box([0,58,122],[65,66,39],iron,m.mid?7:0,[-9,0,0]);
  m.at([0,61,134],[-9,0,0],()=>{
    m.turn([0,0,0],m.mid?[[0,34],[14,40],[28,37],[28,29],[23,25]]:[[0,33],[25,31]],
      m.choose(5,6,9,12),m.mid?[track,steel,tin,iron]:steel,front,"gced8c9");
    if(m.near) {
      m.drum([0,0,23],18,4,9,"ga3bcb7",front);
      m.box([0,37,13],[36,11,15],red);
    }
  });
  if(m.low) {
    m.box([-111,45,2],[17,26,62],faded);
    m.stamp([-121,45,2],44,16,ink.caution,white,[0,-90,0]);
    for(const s of pair)
      m.tube([[s*31,80,-114],[s*31,143,-54],[s*31,142,25],[s*31,85,89]],9,3,sun);
    return;
  }
  // Stiffening flutes follow the curvature of the moulding.
  m.tube([[0,77,-121],[0,114,-105],[0,143,-64],[0,150,-20],[0,143,27],
    [0,120,62],[0,85,105]],11,5,sun);
  for(const s of pair) {
    m.box([s*111,45,2],[17,26,62],faded,0,[0,0,-s*4]);
    m.stamp([s*121,45,2],44,16,ink.caution,white,[0,s*90,-s*4]);
    if(m.near) {
      m.tube([[s*54,93,-102],[s*47,129,-63],[s*43,141,-19],
        [s*44,132,28],[s*57,89,81]],7,4,yellow);
      m.box([s*43,49,114],[18,29,20],teal,0,[0,21*s,0]);
    }
  }
  m.box([0,48,-136],[75,63,37],teal);
  m.tube([[-29,64,127],[-81,56,103],[-113,32,52],[-121,24,-24],
    [-110,40,-81],[-77,51,-123],[-18,41,-146]],6,4,track);
  if(m.near) {
    m.box([0,49,-154],[49,39,9],iron);
    m.stamp([0,49,-160],42,33,ink.tag,kraft,[0,180,0]);
  }
}

function brokenAxle(m) {
  // A half shaft from a quarry hauler. It rests on the sheared coupling
  // and the outside of the brake drum. A section of brake line hangs loose.
  m.at([0,0,0],[0,0,m.choose(9.5072,9.741,10.5183,10.4698)],()=>{
    if(m.far){
      m.turn([0,0,0],[[-458,72],[-370,72],[-362,51],[115,58],[116,183],[249,183]],6,
        [iron,steel,paint,track,rust],[0,30,-90],steel);
      m.box([95,133,4],[139,107,150],faded);
      return;
    }
    const hubN=m.choose(6,8,10,12);
    m.turn([0,0,0],m.mid?[[-458,69],[-414,75],[-382,72],[-364,51],[-49,49],[12,77],[123,82]]:
      [[-458,73],[-374,73],[-366,50],[125,57]],m.mid?7:6,
      m.mid?[steel,iron,rust,paint,teal,iron]:[iron,rust,paint],axle);
    const drum=m.mid?[[99,125],[118,185],[168,185],[175,180],[184,185],[235,181],[244,158],[231,140]]:
      [[107,184],[217,185],[243,156]];
    m.turn([0,0,0],drum,hubN,m.mid?[iron,steel,track,iron,steel,rust,tin]:[steel,rust],[0,180/hubN,-90],iron);
    m.turn([0,0,0],m.mid?[[224,101],[259,97],[264,63],[301,59]]:[[222,78],[289,65]],
      hubN,m.mid?[rust,paint,iron]:rust,axle,teal);
    m.box([91,148,4],[131,98,148],faded,m.mid?19:0);
    if(m.low) {
      m.box([-163,-16,0],[96,135,91],teal);
      m.stamp([91,199,2],97,65,ink.caution,yellow,top);
      m.stamp([290,0,0],63,63,ink.bolt,tin,[0,90,0]);
      for(const [y,z] of ring(5,(a,b)=>[116*a,116*b]))m.stamp([244,y,z],39,39,ink.bolt,tin,[0,90,0]);
      return;
    }
    m.box([29,151,0],[39,59,183],iron);
    m.box([-157,0,0],[80,139,142],teal,16,[6,0,0]);
    m.stamp([-157,-6,73],46,42,ink.tag,white,[6,0,0]);
    m.stamp([91,199,2],97,65,ink.caution,yellow,top);
    m.stamp([302,0,0],66,66,ink.bolt,worn,[0,90,0]);
    for(const [i,[y,z]] of ring(6,(a,b)=>[122*a,122*b]).entries()){
      if(i===4) continue;
      m.drum([m.near?248:239,y,z],m.near?17:16,m.near?43:24,6,i===3?rust:tin,axle);
    }
    if(!m.near) return;
    for(const side of pair) {
      m.drum([-157,31,side*63],14,34,6,tin,front);
      m.drum([27,149,side*87],14,24,5,steel,front);
    }
    m.tube([[54,144,-83],[4,147,-88],[-127,104,-89],[-181,56,-72],
      [-259,41,-63],[-287,12,-5]],10,4,tire);
    m.drum([-413,0,0],79,17,8,rust,axle);
  });
}

function point(m) {
  // Hard-faced excavator tooth. The cracked adapter still carries its pin.
  // The chipped cutting edge exposes bright alloy through the body colour.
  const outline=[[-239,23],[-211,0],[158,4],[258,19],[259,49],[58,131],[-206,162],[-239,143]];
  if(m.far) {
    m.plate([0,0,0],outline,178,paint);
    m.drum([-112,80,0],49,211,6,steel,front);
    m.plate([0,0,0],[[167,7],[265,21],[260,58],[149,87]],188,tin);
    m.box([-145,155,0],[168,29,156],rust,0,[0,0,-5]);
    return;
  }
  m.plate([0,0,0],outline,154,paint);
  m.plate([0,0,0],[[-244,32],[-212,3],[-40,1],[3,136],[-205,169],[-244,146]],178,faded);
  m.plate([0,0,0],[[158,6],[263,17],[269,36],[260,54],[172,86],[148,68]],169,tin);
  m.box([-243,84,0],[21,95,116],iron);
  for(const side of pair){
    const rot=side>0?front:[-90,0,0];
    m.turn([-123,85,side*81],m.low?[[0,55],[26,55]]:[[0,52],[15,61],[22,61],[22,39],[16,35]],
      m.choose(5,6,9,12),m.low?iron:[rust,iron,worn,iron],rot,track);
    m.plate([0,0,side*76],[[-38,29],[157,19],[193,64],[-12,121]],23,steel);
    if(m.low) m.stamp([-123,85,side*109],57,57,ink.bolt,tin,[0,side>0?0:180,0]);
    if(m.mid) {
      m.drum([-123,85,side*99],26,19,7,steel,rot,tin);
      m.stamp([-123,85,side*110],34,34,ink.bolt,worn,[0,side>0?0:180,0]);
      m.plate([0,0,side*88],[[15,53],[146,27],[172,36],[31,69]],9,worn);
      m.box([-140,153,side*57],[161,27,33],iron,0,[0,0,-7]);
      // Strips of tungsten cladding welded lengthwise into the shovel tip.
      m.plate([0,0,side*44],[[25,109],[183,60],[195,90],[55,139]],28,steel);
      m.box([-242,85,side*72],[42,152,26],rust,0,[0,0,-5]);
    }
  }
  if(!m.mid) {
    m.box([-128,161,0],[123,18,82],teal,0,[0,0,-7]);
    m.stamp([-128,172,0],90,44,ink.tag,kraft,[-90,0,-7]);
    return;
  }
  m.box([-252,85,0],[12,73,95],track);
  m.box([-128,161,0],[123,18,82],teal,8,[0,0,-7]);
  m.stamp([-128,172,0],90,44,ink.tag,kraft,[-90,0,-7]);
  if(!m.near) return;
  for(const s of pair) {
    m.box([-36,73,101*s],[18,114,24],rust,0,[0,0,13]);
    for(const x of [-198,-64])m.drum([x,156-(x+130)*.12,s*59],10,25,6,worn);
    m.box([241,61,s*43],[38,12,42],worn,0,[0,0,-22]);
  }
  for(let i=0;i<2;i++)m.box([-257,69+i*31,0],[11,7,84],steel);
  m.plate([0,0,4],[[21,35],[249,21],[270,39],[146,85],[33,100]],41,iron);
}

function sampleSack(m) {
  // A torn kraft sack of ore samples. Folded paper rolls back from
  // the split gusset. The bunched mouth lies on the spilled ore.
  const paper="rbfa678",fold="r957349",band="r315d59",print="r883e28";
  if(m.far) {
    m.shell([-46,0,0],[[0,432,286,35],[103,501,299,48],[165,362,192,68]],kraft);
    m.drum([229,49,0],109,92,6,ore);
    m.box([-41,151,0],[67,29,214],band,0,[0,2,0]);
    return;
  }
  const profile=m.mid?[
    [-301,83,19,144,0],[-239,80,73,149,0],[-154,88,85,168,-5],
    [-120,88,88,168,-5],[-21,87,84,161,1],[18,82,81,147,2],[42,79,79,147,2],
    [126,65,65,154,-12],[209,55,39,118,-14]]:
    [[-301,90,28,122],[-215,86,87,162],[-71,88,88,167],[6,86,86,153],[208,53,48,120]];
  const n=m.choose(4,8,12,16);
  const rounded=a=>Math.sign(a)*Math.pow(Math.abs(a),.69);
  const rows=profile.map(([x,y,h,r,z=0],j)=>ring(n,(co,si,i)=>{
    // The lower face slumps flat, while the tucked corners still lift.
    const foldIn=m.mid&&j>0&&j<profile.length-1?Math.sin(i*5+j*1.7)*4:0;
    return [Math.min(0,-y+(h+foldIn)*rounded(co)),x,z+(r+foldIn)*rounded(si)];
  }));
  m.at([0,0,0],axle,()=>m.loft(rows,m.mid?
    [fold,kraft,band,paper,band,print,kraft,fold]:[kraft,paper,band,fold],ore,.09));
  m.box([-304,82,0],[14,47,286],fold,0,[-3,0,-5]);
  // A broad, flat fan of fines seals the foot of the spill.
  m.turn([199,0,-4],[[0,109],[39,108],[83,68]],m.mid?7:5,stone);
  const chunks=[[187,35,57,54,75,ore],[262,18,-40,48,70,mineral],[231,19,69,52,54,oxide],
    [294,6,24,48,44,ore],[193,51,-47,54,64,stone],[220,59,7,53,73,mineral]];
  for(const [i,[x,y,z,r,h,c]] of chunks.slice(0,m.choose(1,2,4,6)).entries()) {
    m.turn([x,y,z],[[0,r*.8],[h*.5,r],[h,r*.47]],5,c,[i*3-9,36*i,4-i]);
  }
  if(!m.mid) {
    m.box([-66,172,12],[82,18,118],paper,0,[4,3,0]);
    m.stamp([-66,182,12],69,94,ink.tag,kraft,[-86,3,0]);
    return;
  }
  m.tube([[-305,72,139],[-244,83,152],[-162,93,160],[-43,87,160],[33,81,144],[117,63,140],[211,42,103]],6,3,fold);
  m.plate([179,98,52],[[-37,-23],[35,-13],[81,41],[-6,16]],62,paper,[4,-5,0]);
  m.plate([199,88,-51],[[-42,-26],[36,-15],[21,9],[-3,17],[-51,0]],94,kraft,[5,-11,8]);
  m.box([-66,172,12],[82,18,118],paper,0,[4,3,0]);
  m.stamp([-66,182,12],69,94,ink.tag,kraft,[-86,3,0]);
  if(m.near) {
    m.tube([[-299,82,-134],[-209,104,-144],[-134,95,-171],[35,78,-140],[201,61,-121]],7,4,fold);
    for(let i=0;i<4;i++) m.box([-310,77,101-i*65],[12,28,11],sand,0,[-3,0,-9]);
    m.plate([-260,118,-73],[[-47,-17],[28,-14],[92,47],[-38,15]],51,paper,[0,-8,-6]);
    m.plate([-251,113,68],[[-31,-23],[58,-3],[97,31],[-5,23]],33,kraft,[12,0,4]);
  }
}

function radiator(m) {
  // Stone strike through a hauler's cooler. Three surviving fan blades,
  // torn hose and the punched-in corner of the radiator's steel grille.
  if(m.far) {
    m.box([0,247,-27],[561,494,97],track);
    for(const s of pair)m.box([s*253,251,0],[66,488,163],teal);
    m.drum([0,249,40],180,85,7,iron,front);
    m.drum([0,249,77],65,37,5,tin,front);
    return;
  }
  m.plate([0,0,-32],[[-271,17],[262,17],[271,456],[184,486],[-255,486]],75,track);
  for(const s of pair) {
    m.box([s*245,247,-1],[72,480,153],teal,m.mid?14:0,[0,0,s<0?1:0]);
    m.box([s*234,21,0],[111,42,174],iron);
    m.box([s*247,443,0],[89,39,173],steel);
    if(m.mid) {
      m.box([s*247,207,76],[41,262,13],blue,0,[0,0,s*2]);
      m.stamp([s*247,287,84],31,88,s>0?ink.tag:ink.caution,white,[0,0,s*2]);
    }
  }
  const center=[-6,246,0];
  if(m.low){
    for(const s of pair)m.stamp([0,253,s>0?7:-71],398,381,ink.vents,iron,[0,s>0?0:180,0]);
    m.stamp([-6,246,98],55,55,ink.bolt,tin);
    m.drum([-6,246,22],178,73,9,iron,front);
    m.drum([-6,246,72],48,49,6,steel,front);
    for(const a of [34,123,255])
      m.box([-6+98*Math.cos(a*.01745),246+98*Math.sin(a*.01745),58],[120,48,26],tin,0,[0,0,a]);
    return;
  }
  m.box([-44,476,0],[426,43,141],iron);
  m.plate([0,0,61],[[149,459],[229,427],[264,437],[159,496]],21,steel);
  // The same pressings read through the back on a tipped unit.
  for(const s of pair)m.stamp([0,253,s>0?7:-71],398,381,ink.vents,iron,[0,s>0?0:180,0]);
  m.at(center,[],()=>{
    const ringPath=ring(m.near?16:12,(x,y,i)=>[175*x,175*y,i===3?47:62]);
    m.tube(ringPath,19,m.near?4:3,iron,true);
    for(const s of pair)m.box([s*173,0,28],[34,39,65],steel);
    m.drum([0,0,41],47,89,9,steel,front);
    m.stamp([0,0,87],55,55,ink.bolt,tin);
    for(const [i,a] of [11,139,242].entries())m.at([0,0,51],[0,0,a],()=>{
      m.plate([0,0,0],[[13,-26],[106,-35],[150,-14],[133,36],[88,40],[20,9]],18,
        i===1?rust:tin,[i===2?-12:10,0,0]);
    });
    if(m.near) {
      // Sheared stub and bent brace below the fan.
      m.plate([0,0,49],[[5,20],[33,13],[65,41],[41,53],[14,44]],19,steel);
      for(const a of [-38,63,209])m.at([0,0,0],[0,0,a],()=>{
        m.box([113,0,16],[154,26,22],iron);
      });
    }
  });
  m.drum([-149,500,-21],40,63,7,steel);
  m.tube([[-152,517,-19],[-194,553,-16],[-306,525,-17],[-326,446,-38],
    [-315,329,-38],[-351,275,-33]],27,6,tire);
  if(m.near) {
    for(let i=0;i<6;i++){
      const x=-162+65*i;
      m.box([x,254,-69],[21,363,14],i<2?rust:steel,0,[0,0,i===4?5:0]);
    }
    m.drum([97,500,7],35,42,8,paint);
    m.stamp([97,523,7],38,38,ink.bolt,tin,top);
    m.tube([[-332,436,-36],[-328,400,-36]],33,6,rust);
  }
}

function cabLight(m) {
  // A matched work light and amber marker on a torn mounting shoe. The
  // main reflector has lost its lens. A bent wire crosses the open socket.
  const amber="ab64d22",glass="g8eada9";
  if(m.far) {
    m.plate([0,0,0],[[-211,21],[201,21],[191,211],[-208,224]],195,blue);
    m.box([-11,23,-17],[377,46,222],steel);
    m.drum([-78,121,106],96,69,7,tin,front);
    m.drum([106,121,106],68,69,6,amber,front);
    m.box([-8,215,23],[381,28,211],paint);
    return;
  }
  m.shell([0,0,0],[[28,368,176,31],[58,422,217,31],[184,422,217,31],
    [209,393,199,29,-8,0]],m.mid?[iron,blue,track]:blue,[],iron);
  m.box([-11,26,-5],[352,44,199],steel);
  m.box([-6,212,26],[409,25,219],paint,m.mid?24:0,[0,0,-2]);
  for(const [i,x] of [-76,106].entries()) {
    const r=i===0?94:67;
    const profile=m.mid?[[0,r],[31,r],[42,r-8],[42,r-15],[15,r-24]]:[[0,r],[39,r-8]];
    m.turn([x,121,99],profile,m.low?8:m.near?10:8,m.mid?[tire,worn,tin,steel]:iron,front,i?amber:tire);
    if(!m.mid)continue;
    if(!i) {
      // Stepped silver parabolic cup with a blackened bulb still inside.
      m.turn([x,121,112],[[0,56],[11,52],[11,45],[6,22]],7,[tin,worn,iron],front,pitch);
      m.drum([x,121,121],19,26,5,glass,front);
    } else {
      m.turn([x,121,112],[[0,48],[22,42],[32,28]],7,[amber,"ad68028"],front,"ae0982a");
      if(m.near) {
        for(const y of [-17,0,17])
          m.box([x,121+y,144],[39,5,8],"ae2a04c");
      }
    }
  }
  if(m.low) {
    m.stamp([83,223,34],99,63,ink.tag,kraft,[-90,0,-2]);
    m.stamp([0,120,-110],137,94,ink.vents,blue,[0,180,0]);
    m.drum([106,121,139],35,13,6,"ae0982a",front);
    m.box([-6,119,145],[283,24,21],steel);
    return;
  }
  for(const s of pair){
    m.plate([s*186,0,0],[[-106,0],[97,0],[156,45],[135,61],[-89,39]],26,iron,[0,-90,0]);
    m.drum([s*206,93,6],33,27,6,track,axle,steel);
    m.stamp([s*221,93,6],36,36,ink.bolt,steel,[0,s*90,0]);
    m.tube([[-182,183,83],[-178,148,143],[-153,114,156],[-72,91,166],
      [1,91,146],[8,107,88]].filter((p,i)=>m.near||i!==1&&i!==4).map(([x,y,z])=>[x,121+s*(y-121),z]),6,4,steel);
  }
  m.stamp([0,120,-110],137,94,ink.vents,blue,[0,180,0]);
  if(!m.near)return;
  m.tube([[-139,122,-81],[-139,115,-148],[-105,69,-167],[-37,42,-160],[31,33,-132]],12,5,tire);
  m.box([32,35,-131],[49,42,63],red,6,[0,-18,0]);
  m.stamp([83,223,34],99,63,ink.tag,kraft,[-90,0,-2]);
  for(const x of [-124,104])m.box([x,24,97],[54,29,32],rust);
}

const parts={
  ochre_ore_skip: oreSkip,
  ochre_haul_reel: haulReel,
  ochre_tricone: tricone,
  ochre_pit_helmet: pitHelmet,
  ochre_broken_axle: brokenAxle,
  ochre_digging_point: point,
  ochre_sample_sack: sampleSack,
  ochre_radiator: radiator,
  ochre_cab_light: cabLight
};

const pack = models(parts);
writeFileSync(new URL("../ochre.glb",import.meta.url),fieldGLB(pack));

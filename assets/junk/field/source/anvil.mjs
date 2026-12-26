import { writeFileSync } from "node:fs";
import { each, fieldGLB, ink, models, ring, spin } from "./field_kit.mjs";

// Anvil. Chilled iron, dark refractories and cracked enamel on the remains
// of the casting line. Original geometry. Dimensions in millimetres.
const iron="m424548",steel="m77817f",cut="ma1a69e",edge="mbebba8",dark="m29292b",black="m232527";
const hot="mb45a36",oxide="m853d27",rust="m723a29",stain="m573532",burn="m665141";
const brass="cb18b50",copper="ca5633a",bloom="c4c7771",bronz="c966633";
const enamel="p366466",bay="p427e78",blue="p385363",cyan="p8faca3",chalk="pc8c5b0";
const red="p9e3727",amber="pce8435",lemon="pe0ae4e",pale="rd5c097";
const rubber="r212428",belt="r353538",braid="r837868",fire="rbd8359",clay="r904932";
const coke="r383639",slag="r51423f",lime="r898379",ash="raca089",sand="rc89460";
const wood="w9f6639",oak="w644636",pine="wc49661",fresh="wdbac76";
const pair=[-1,1],top=[-90,0,0],axle=[0,0,-90],front=[90,0,0];

function crucible(m) {
  // Retired tilting crucible, spout chipped on the left. The last heel
  // solidified inside. The lining, cavity and heel are one sealed profile.
  if(m.far){
    m.turn([0,0,0],[[0,136],[233,199],[348,214]],8,[stain,steel],[],coke);
    for(const s of pair)m.box([s*209,223,0],[143,68,71],iron);
    m.box([0,336,192],[97,38,147],fire,0,[10,0,0]);
    return;
  }
  const n=m.choose(0,8,12,12);
  const plan=m.low?
    [[0,143],[169,193],[236,201],[317,207],[362,224],[368,172],[278,153]]:
    [[0,128],[29,156],[170,196],[240,207],[245,193],[316,202],
      [322,224],[358,223],[373,193],[356,166],[265,142]];
  const keys=m.low?[stain,steel,oxide,fire,ash,slag]:
    [iron,rust,steel,iron,oxide,clay,fire,ash,fire,slag];
  m.loft(plan.map(([y,r])=>ring(n,(x,z,i)=>{
    const lip=i===n/4 && y>=317;
    const wobble=y>342?Math.sin(i*4.2)*6:0;
    return [r*x+(lip?12:0),y+wobble-(lip?21:0),r*z+(lip?83:0)];
  })),keys,coke);
  for(const s of pair) {
    if(m.low){
      m.drum([s*219,208,0],55,137,6,iron,axle,steel);
    }else{
      m.box([s*195,205,0],[43,143,119],blue);
      m.turn([s*202,205,0],[[-9,58],[26,59],[27,39],[81,39],[82,47],[93,47]],
        m.near?7:6,[iron,hot,steel,dark,iron],[0,0,-s*90],cut);
      m.stamp([s*296,205,0],42,42,ink.bolt,iron,[0,s*90,0]);
    }
  }
  m.turn([37,m.low?268:252,31],[[0,80],[33,56],[42,31]],6,stain,[],burn);
  if(m.low)return;
  m.box([0,204,198],[134,56,22],amber);
  m.stamp([0,204,210],112,43,ink.caution,amber);
  if(!m.near)return;
  for(const s of pair)
    m.box([s*144,108,93],[24,150,32],iron,0,[0,-s*35,-s*15]);
  for(const [x,z,r] of [[-90,-23,48],[-58,52,36],[52,-72,55]]){
    m.turn([x,257,z],[[0,r],[22,r*.82],[33,r*.49]],5,burn,[6,x,7],iron);
  }
  // Several seams of metal froze during the last pour.
  m.beam([13,355,194],[12,337,312],23,13,cut);
  m.beam([11,338,308],[12,303,273],19,17,steel);
  m.beam([12,304,278],[26,283,190],15,19,steel);
  for(const s of pair) {
    m.drum([s*214,153,40],12,20,5,brass,axle);
    m.stamp([s*217,258,-39],18,18,ink.bolt,cut,[0,s*90,0]);
  }
  m.beam([69,309,187],[79,142,167],15,17,stain);
  m.box([-49,202,-191],[74,45,29],pale,0,[0,12,0]);
  m.stamp([-52,202,-206],57,36,ink.tag,pale,[0,192,0]);
}

function castingFlask(m) {
  // Lower half of an old two-part wooden sand mould. The pattern left a
  // double boss and a narrow gate. One end is crumbling away by the riser.
  if(m.far) {
    m.box([0,72,0],[646,144,432],wood);
    m.box([0,140,0],[593,36,351],sand);
    for (const s of pair)m.drum([s*148,156,0],93,16,6,coke);
    m.box([0,152,0],[317,19,71],slag);
    return;
  }
  m.box([0,69,0],[584,123,356],oak);
  for (const s of pair) {
    m.box([s*305,81,0],[42,162,389],wood);
    m.box([0,82,s*192],[664,152,41],s===1?pine:wood);
    if(m.mid) {
      m.stamp([0,160,s*192],493,27,ink.wood,pine,top);
      m.box([s*332,89,0],[41,81,146],enamel);
      m.box([s*355,107,0],[78,28,143],iron);
      m.box([s*383,94,0],[32,38,165],bay);
      for(const j of pair) {
        m.box([s*261,85,j*208],[47,162,25],iron);
        m.box([s*266,161,j*175],[51,19,90],steel);
        m.stamp([s*266,172,j*192],29,27,ink.bolt,iron,top);
      }
    } else {
      m.box([s*348,108,0],[91,51,164],enamel);
      m.box([s*272,84,0],[45,161,440],iron);
    }
  }
  m.box([0,134,0],[574,24,349],sand);
  // The casting is still stuck in its runners, one side sheared under the feed.
  const n=m.low?7:m.near?9:7;
  for(const s of pair){
    const r=s<0?82:99;
    if (m.low)m.drum([s*148,146,0],r,32,n,slag,[],iron);
    else m.turn([s*148,139,0],[[0,r+9],[24,r-7],[23,r*.62],
      [36,r*.55],[38,r*.28],[17,r*.26]],n,[stain,iron,steel,burn,dark],[],slag);
  }
  m.box([-8,149,0],[217,19,61],iron);
  m.box([-11,150,-84],[38,16,136],slag);
  if(m.low)return;
  m.drum([-9,154,-126],39,31,7,oxide,[],coke);
  m.box([42,81,212],[144,85,16],blue,0,[0,0,-5]);
  m.stamp([42,81,221],127,68,ink.tag,pale,[0,0,-5]);
  if(!m.near)return;
  for (const s of pair) {
    m.box([s*312,166,76],[59,36,61],steel);
    m.drum([s*311,190,77],17,49,6,iron,[],cut);
    m.box([s*139,94,-211],[119,33,15],red,0,[0,0,-14]);
  }
  for(const [x,z,r] of [[-229,102,37],[-195,124,33],[-254,141,23],[-157,132,19]]){
    m.turn([x,141,z],[[0,r],[23,r*.61]],5,fire,[6,x,11],sand);
  }
  m.beam([-205,162,167],[-127,137,74],23,9,oak);
  m.box([197,151,-131],[115,20,26],pine,0,[0,-16,0]);
}

function liftChain(m) {
  // Five oval lift links. The outer end still carries a red clevis and
  // a corroded pin. Alternate links roll towards the ground under load.
  const links=[[-216,0,-32,-24],[-109,1,7,-14],[2,0,25,2],[109,1,1,19],[209,0,-53,34]];
  if(m.far){
    for (const [x,t,z,a] of links)
      m.box([x,t?47:23,z],[152,t?84:46,t?41:110],t?rust:steel,0,[0,a,0]);
    m.box([-297,48,-78],[105,75,116],red,0,[0,-24,0]);
    return;
  }
  for(const [i,[x,t,z,a]] of links.entries()){
    const tilt=[-4,61,6,-64,1][i], h=[19,51,20,52,17][i];
    const len=m.near?10:m.low?6:8,thick=m.choose(0,3,4,5);
    m.at([x,h,z],[tilt,a,0],()=>{
      m.tube(ring(len,(c,s)=>[c*53+Math.tanh(4*c)*22,0,s*41]),
        18,thick,[burn,steel,hot,iron,steel][i],true);
      if(m.near&&i%2===0)m.drum([0,0,-39],19,28,5,iron,axle);
    });
  }
  m.at([-293,42,-75],[0,-24,0],()=>{
    if(m.low){
      m.box([0,0,0],[91,83,144],red);
      m.box([0,0,64],[55,53,52],steel);
      return;
    }
    m.tube([[4,0,-56],[-47,0,-55],[-86,-9,-26],[-83,-16,28],
      [-54,-5,52],[4,0,56]],22,5,red);
    m.drum([0,0,0],18,166,6,cut,front);
    for(const s of pair)m.drum([0,0,54*s],32,37,7,red,front,oxide);
    m.drum([0,0,82],25,24,6,brass,front);
    if(m.near)m.stamp([0,0,95],31,31,ink.bolt,iron);
  });
}

function slagCake(m) {
  // Slag freezes against the curved pot. The smooth bands belong on the
  // underside. Cooling has peeled and split the upper skin into rafts.
  const matte="m65513f",scale="m374346",glass="g30585b",milk="r998065";
  const n=m.choose(8,9,11,14);
  const rows=m.far?[[0,161],[97,256],[162,242]]:m.low?
    [[0,153],[72,241],[118,259],[152,251],[164,209]]:
    [[0,149],[31,193],[76,235],[121,252],[132,271],
      [153,255],[154,229],[163,193]];
  m.loft(rows.map(([y,r],j)=>ring(n,(c,s,i)=>{
    const u=1+.056*Math.sin(7*i)+.086*c*s-.19*Math.max(c,0);
    const raise=y===0||j===rows.length-1?0:(y*.046*Math.sin(i*2.4));
    return [r*u*c+raise*.8,y+raise,r*u*(.89*s+.04*c)+raise];
  })),m.far?[iron,burn]:m.low?[slag,oxide,iron,burn]:
    [iron,slag,scale,oxide,burn,scale,matte],dark);
  // The ragged pour follows the runner past the side of the pot.
  if(!m.far) {
    m.beam([68,146,-108],[197,185,-155],56,55,stain);
    m.beam([196,184,-154],[327,163,-132],42,48,iron);
    m.beam([291,164,-138],[309,239,-84],39,34,hot);
    if(m.mid) {
      m.beam([126,167,-138],[235,199,-146],22,18,rust);
      m.beam([230,196,-148],[311,176,-126],18,13,brass);
    }
  }
  if(m.far){
    m.drum([43,164,27],145,80,6,scale,[],slag);
    m.box([239,161,-116],[176,88,85],iron);
    return;
  }
  // A fractured shell exposes black glass and a little copper prill.
  const chips=[
    [[-201,-18],[-96,-177],[-28,-159],[-46,-21],[-92,61],[-172,49]],
    [[-14,-167],[112,-129],[76,-59],[23,1],[-29,-21]],
    [[129,-112],[193,-34],[171,56],[84,106],[56,48],[79,-16]],
    [[-72,86],[-43,35],[-7,4],[40,27],[56,139],[31,169],[-74,134]]
  ];
  for (const [i,shape] of chips.entries()) {
    const base=shape.map(([x,z])=>[x*1.08,139,z*1.06]);
    const crown=shape.map(([x,z])=>[x*.96+6*i-8,177+6*i+z*(i%2?.19:-.25)+x*(i>1?-.19:.018),z*.88]);
    m.loft([base,crown],i%2?oxide:iron,[scale,stain,glass,iron][i]);
  }
  if(m.low)return;
  for(const [x,z,u,v] of [[-123,140,-37,18],[-37,18,-18,-179],[-37,18,42,8],
    [42,8,120,-123],[42,8,77,158],[74,-54,135,-48]]){
    m.beam([x,165,z],[u,163,v],6,9,bronz);
  }
  for(const [x,z,r,y] of [[-125,-55,53,176],[-169,-32,24,169],[18,96,32,202]].slice(0,m.near?3:2)){
    m.turn([x,y,z],[[0,r*.78],[17,r],[21,r*.56],[15,r*.42]],6,
      [scale,burn,iron],[x<0?13:-11,0,-5],black);
  }
  if(!m.near)return;
  m.beam([304,171,-130],[341,156,-109],31,24,steel);
  m.beam([108,175,70],[157,150,121],42,37,stain);
  m.beam([134,154,103],[106,188,190],27,33,scale);
  m.plate([-208,126,86],[[-55,-16],[71,-32],[77,21],[15,45],[-41,30]],
    27,rust,[0,-52,11]);
  for(const [x,z,r] of [[-83,103,26],[-109,86,22],[-123,76,14]]){
    m.turn([x,151,z],[[0,r],[34,r*.81],[41,r*.34]],5,x<0?glass:burn,[0,x,x*.05],x>0?brass:milk);
  }
}

function gearBlank(m) {
  // A rejected gear partway through hobbing. A saw cut, three broken
  // teeth and a streak of layout blue remain on the unfinished quadrant.
  if(m.far) {
    m.turn([0,0,0],[[0,231],[75,236],[76,105],[130,85]],8,[oxide,steel,iron],[],dark);
    m.box([235,39,0],[91,63,147],steel);
    return;
  }
  if(m.low){
    m.turn([0,0,0],[[0,223],[78,227],[80,177],[63,145],[121,98],[125,53],[84,51]],
      10,[rust,cut,iron,steel,edge,dark],[],coke);
  }else{
    m.turn([0,0,0],[[0,204],[14,231],[74,232],[84,219],[84,174],
      [56,164],[49,148]],m.near?16:12,[burn,rust,iron,cut,slag,oxide],[],stain);
    m.turn([0,38,0],[[0,119],[21,111],[33,88],[83,85],[95,78],[96,47],[38,45]],
      m.near?10:8,[iron,steel,blue,steel,edge,dark],[],black);
  }
  // The cut teeth are trapezoids with a narrow crest. Preserve the
  // missing section in the reduction so its profile stays asymmetric.
  const count=m.low?10:16;
  for(let i=0;i<count;i++){
    if(i===1 || i===count-1 || i===count-2)continue;
    m.at([0,0,0],[0,-360*i/count,0],()=>{
      const b=i===0?247:275;
      m.plate([0,43,0],[[210,-31],[b,-23],[b,24],[210,32]],62,
        i===0?hot:i%5===0?steel:burn,top);
    });
  }
  if(m.low)return;
  for (const s of pair) {
    m.box([s*121,55,8],[119,25,39],burn);
    m.box([0,56,s*138],[36,28,102],oxide);
  }
  m.box([164,78,-103],[53,24,97],blue,0,[0,30,0]);
  m.stamp([164,91,-103],39,81,ink.caution,chalk,[-90,30,0]);
  if(!m.near)return;
  for (const [x,z] of ring(4,(a,b)=>[(a+b)*95,(a-b)*95])){
    m.drum([x,62,z],19,45,6,iron,[],cut);
    m.stamp([x,85.5,z],22,22,ink.bolt,iron,top);
  }
  m.beam([190,87,68],[224,87,82],9,9,dark);
  m.box([32,114,-39],[23,27,21],oxide,0,[0,-11,0]);
}

function bentRail(m) {
  // Ladle track torn out at the fishplate. Both ends of the rail are
  // distorted. The timber pad still carries the clip bolts and their feet.
  if(m.far) {
    m.box([-112,47,0],[179,94,452],oak);
    m.box([176,47,-31],[158,94,338],pine,0,[0,-12,0]);
    m.box([-129,151,0],[688,146,128],oxide);
    m.beam([156,159,0],[424,230,-206],133,144,iron);
    m.box([-171,227,0],[566,24,87],cut);
    return;
  }
  m.box([-118,56,0],[180,112,456],oak,0,[0,9,0]);
  m.box([-115,111,0],[211,29,329],iron);
  m.box([181,54,-14],[164,108,322],wood,0,[0,-12,0]);
  m.box([177,111,-27],[193,27,268],burn,0,[0,-12,0]);
  const stations=m.low?[[-430,149,43],[-267,122,0],[160,122,0],[417,188,-201]]:
    [[-430,151,48],[-331,133,13],[-215,122,0],[112,122,0],[209,124,-22],
      [303,142,-91],[372,169,-154],[417,198,-201]];
  function rail(a,b,half,k,offset=0) {
    m.loft(stations.map(([x,y,z],i)=>{
      if(i===0)x+=offset;
      if(i===stations.length-1)x-=offset;
      return [[x,y+a,z-half],[x,y+a,z+half],[x,y+b,z+half],[x,y+b,z-half]];
    }),k,rust);
  }
  rail(0,27,87,rust);
  rail(21,133,22,oxide,8);
  rail(119,156,52,steel,17);
  if(m.low) {
    rail(152,162,34,cut,11);
    return;
  }
  rail(148,166,39,cut,24);
  for(const s of pair){
    m.box([-78,196,s*26],[325,73,27],iron);
    m.box([-110,139,104*s],[56,29,83],burn);
    m.box([179,141,s*96-25],[58,31,77],oxide,0,[0,-12,0]);
    if (m.near){
      for(const x of [-186,-94,17])m.drum([x,196,s*43],22,29,6,steel,front,burn);
      m.drum([-110,160,117*s],21,44,6,iron,[],steel);
      m.drum([177,164,113*s-25],19,46,6,stain,[],steel);
      m.stamp([-110,183,117*s],27,27,ink.bolt,steel,top);
      m.stamp([177,188,113*s-25],24,24,ink.bolt,iron,top);
    }
  }
  m.box([-117,197,49],[119,55,25],lemon);
  m.stamp([-117,197,63],101,39,ink.caution,lemon);
  if(!m.near)return;
  m.beam([364,299,-167],[472,298,-229],27,15,steel);
  m.beam([367,185,-142],[458,176,-184],38,17,stain);
  m.plate([185,34,150],[[-74,-78],[21,-61],[9,107],[-47,62]],32,pine,[95,-9,3]);
  m.plate([163,79,141],[[-46,-56],[36,-68],[34,69],[3,116]],29,fresh,[98,4,-7]);
  m.plate([195,55,143],[[-18,-55],[36,-27],[25,49],[12,124]],29,wood,[88,17,6]);
  m.box([-48,59,-200],[82,36,158],wood,0,[3,-21,9]);
  m.beam([-217,184,-17],[-267,141,-152],18,14,stain);
  m.beam([-192,167,-94],[-137,172,-25],14,16,steel);
}

function flatTongs(m) {
  // Broad jaws seized around a short cutoff. The pivot carries one arm
  // over the other, the handles have different heat-bleached grips.
  if(m.far){
    for(const s of pair) {
      m.beam([-278,51,s*94],[341,18,-s*92],39,34,iron);
      m.box([-247,51,s*87],[164,68,48],burn);
    }
    m.box([-249,48,0],[133,96,147],rust);
    m.drum([-101,47,0],54,92,6,steel);
    return;
  }
  m.shell([-261,0,0],[[0,134,134,15],[81,164,152,18],[103,145,120,24]],
    [stain,oxide],[0,6,0],steel);
  for(const s of pair) {
    const y=s<0?65:30;
    const arm=(x,h,z)=>[x,h,s*z];
    if(m.low){
      m.beam(arm(-227,45,92),arm(-97,y,0),34,36,iron);
      m.beam(arm(-104,y,0),arm(338,16,-105),29,32,steel);
      m.box(arm(-262,53,89),[137,80,35],burn,0,[0,s*6,0]);
      m.beam(arm(167,24,-65),arm(354,18,-107),44,36,s>0?red:dark);
      continue;
    }
    m.box(arm(-257,53,87),[132,78,42],burn,9,[0,s*6,0]);
    m.plate(arm(-176,46,93),[[-72,-23],[39,-15],[73,4],[51,21],[-48,29]],36,
      iron,[-s*90,0,0]);
    m.beam(arm(-149,53,95),arm(-93,y,4),43,35,iron);
    m.beam(arm(-104,y,10),arm(18,y,-38),41,33,steel);
    m.tube([arm(-3,y,-34),arm(68,37,-51),arm(196,24,-74),
      arm(289,22,-97),arm(358,25,-99)],16,5,steel);
    m.beam(arm(169,24,-69),arm(318,23,-101),48,40,s>0?red:belt);
    m.beam(arm(307,24,-98),arm(352,25,-102),43,49,s>0?oxide:iron);
    if(m.near){
      for(const [x,z] of [[171,-69],[298,-96]])m.box(arm(x,24,z),[13,43,53],brass,0,[0,s*11,0]);
      m.stamp(arm(232,45,-83),65,29,ink.tape,s<0?cyan:lemon,[-90,s*12,0]);
      m.drum(arm(-244,85,86),14,35,6,steel,[],cut);
    }
  }
  m.drum([-94,47,0],49,82,m.low?7:10,iron,[],burn);
  m.drum([-94,51,0],26,102,6,steel,[],cut);
  if(m.low)return;
  m.stamp([-94,103,0],32,32,ink.bolt,iron,top);
  m.box([-264,105,3],[86,12,61],blue,0,[0,6,0]);
  m.stamp([-264,112,3],72,49,ink.tag,pale,[-90,6,0]);
  if(m.near){
    // A broken keeper hangs from one rein. Its other end used to snap
    // around the second handle to clamp a forging under the hammer.
    m.drum([131,30,62],19,44,6,iron,[],cut);
    m.tube([[134,48,62],[125,55,29],[99,55,-3],[85,45,-48],
      [68,37,-52]],8,5,copper);
    m.drum([-94,86,0],39,11,10,brass,[],bronz);
    m.box([-228,27,109],[86,24,16],steel,0,[0,8,0]);
    m.drum([-282,82,-91],12,28,6,oxide,[],steel);
    m.drum([-290,86,90],13,31,6,oxide,[],iron);
    m.beam([-323,101,54],[-316,103,8],8,6,stain);
    m.beam([-318,104,14],[-296,103,-28],9,7,stain);
    m.beam([-341,96,-12],[-290,52,-37],12,14,hot);
    m.box([-252,21,55],[111,29,42],rust,0,[0,5,0]);
  }
}

function feedBelt(m) {
  // Vulcanised belt peeled off the feeder. A canvas ply shows on both
  // edges. The wire ends curl out of the failed splice above the tail.
  const n=m.choose(4,6,8,10);
  function strip(z,width,depth,key) {
    const row=(x,y,u,v)=>[[x+depth*u,y+depth*v,z-width],[x+depth*u,y+depth*v,z+width],
                         [x-depth*u,y-depth*v,z+width],[x-depth*u,y-depth*v,z-width]];
    const bend=each(n+1,i=>{
      const a=Math.PI*i/n,s=Math.sin(a),c=Math.cos(a);
      return row(-120-111*s,129+111*c,-s,c);
    });
    m.loft([row(depth===6?97:93,168,.48,.87),row(0,218,.35,.94),...bend,
      row(121,18,0,-1),row(depth===6?289:293,18,0,-1)],key);
  }
  strip(0,173,18,belt);
  if(m.far)return;
  function cleat(x,y,a) {
    m.at([x,y,0],[0,0,a],()=>{
      if(m.low)m.box([0,24,0],[34,28,317],rubber);
      else for (const s of pair)
        m.box([0,26,s*85],[28,27,163],rubber,0,[0,-s*18,0]);
    });
  }
  cleat(49,192,-28);
  cleat(-39,225,-10);
  cleat(-129,239,3);
  cleat(-207,196,53);
  cleat(-231,125,92);
  m.box([95,166,0],[36,56,351],amber,0,[0,0,-28]);
  m.box([286,33,-65],[42,43,186],burn);
  m.box([307,24,72],[105,32,113],stain,0,[0,8,2]);
  if(m.low){
    m.beam([97,167,-63],[207,99,-87],18,21,copper);
    m.beam([94,166,69],[168,111,77],22,19,steel);
    return;
  }
  strip(0,176,6,braid);
  for (let i=0;i<4;i++){
    const z=i*86-122;
    m.box([108,164,z],[57,51,36],steel,0,[0,0,-28]);
    m.drum([292,54,z*.52-57],14,30,6,steel,[],cut);
  }
  if(!m.near)return;
  for(const s of pair){
    m.tube([[115,154,46*s],[177,123,54*s],[202,91,72*s],
      [228,82,77*s],[267,88,67*s]],9,4,s<0?copper:braid);
    m.tube([[118,158,129*s],[152,139,144*s],[198,125,176*s]],7,4,steel);
    m.box([139,49,s*71],[25,31,122],rubber,0,[0,-s*18,0]);
  }
  m.box([-183,248,13],[31,15,98],amber,0,[0,0,31]);
  m.stamp([-187,255,13],23,79,ink.caution,lemon,[-90,0,31]);
}

function wornSheave(m) {
  // A self-aligning return sheave ripped from its mount. The belt has
  // snapped, leaving a wide rubber strip wedged in the groove.
  if(m.far) {
    m.box([0,39,0],[411,78,291],enamel);
    m.drum([0,219,0],193,163,8,belt,front,steel);
    m.box([0,147,0],[145,193,319],iron);
    m.box([208,155,19],[109,296,105],rubber,0,[0,0,23]);
    return;
  }
  m.box([0,27,0],[406,54,289],enamel,m.low?0:28);
  m.box([-14,52,0],[335,21,272],iron);
  const n=m.low?8:m.near?14:11;
  if(m.low) {
    m.turn([0,226,0],[[-84,170],[-65,191],[65,191],[84,170]],n,
      [steel,rubber,steel],front,bay);
  }else{
    m.turn([0,228,0],[[-82,152],[-75,186],[-52,188],[-49,157],[49,157],
      [52,189],[79,188],[86,156],[84,128]],n,[bay,cut,steel,dark,bay,cut,bay,steel],front,enamel);
    m.drum([0,228,0],193,95,n,belt,front);
  }
  for(const s of pair){
    const cheek=[[-131,42],[-58,254],[-22,289],[39,282],[122,49]];
    m.plate([0,0,s*106],cheek,54,s===1?blue:enamel);
    if(!m.low) {
      m.plate([0,0,s*130],[[-74,78],[-27,189],[33,183],[70,78]],21,amber);
      m.stamp([0,122,s*142],75,42,ink.caution,lemon,[0,s<0?180:0,0]);
      m.drum([0,228,s*138],60,33,8,burn,front,steel);
    }
  }
  m.drum([0,228,0],39,342,6,steel,front,cut);
  m.beam([78,399,0],[215,293,0],94,33,rubber);
  m.beam([206,305,0],[275,73,0],96,34,belt);
  m.beam([269,84,0],[391,18,0],95,26,rubber);
  if(!m.near)return;
  for(const s of pair){
    m.stamp([0,228,s*172],41,41,ink.bolt,iron,[0,s<0?180:0,0]);
    for(const x of [-148,142]){
      m.drum([x,68,s*95],21,32,6,oxide,[],brass);
      m.stamp([x,85,s*95],23,23,ink.bolt,burn,top);
    }
  }
  for(const k of [-1,0,1]) {
    const x=101*k,y=k===0?342:263;
    m.drum([x,y,-82],20,18,5,oxide,front);
    m.stamp([x,y,-92],21,21,ink.bolt,cut,[0,180,0]);
  }
  m.box([248,149,0],[49,43,99],burn,0,[0,0,16]);
  m.beam([253,151,-33],[273,95,-73],12,14,braid);
  m.beam([259,116,31],[292,61,70],12,13,copper);
}

const parts={
  anvil_crucible: crucible,
  anvil_flask: castingFlask,
  anvil_lift_chain: liftChain,
  anvil_slag_cake: slagCake,
  anvil_gear_blank: gearBlank,
  anvil_bent_rail: bentRail,
  anvil_flat_tongs: flatTongs,
  anvil_feed_belt: feedBelt,
  anvil_worn_sheave: wornSheave
};

const pack = models(parts);
writeFileSync(new URL("../anvil.glb",import.meta.url),fieldGLB(pack));

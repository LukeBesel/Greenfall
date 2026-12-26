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

const parts={
  anvil_crucible: crucible,
  anvil_flask: castingFlask
};

const pack = models(parts);
writeFileSync(new URL("../anvil.glb",import.meta.url),fieldGLB(pack));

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

const parts={
  anvil_crucible: crucible
};

const pack = models(parts);
writeFileSync(new URL("../anvil.glb",import.meta.url),fieldGLB(pack));

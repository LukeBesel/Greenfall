// Base Keeper • lighthouse and microwave relay on a three-caster plinth.
// All paints follow Locker assignments. Diameter changes are cast rings or
// folded sheet. The service door, transmission display and mast face -Z.
// The lamp lens and all powered parts are mounted separately by keeper.gd.
import { write, each, ring, add, spin } from "./forge.mjs";
const axle=[0,0,-90],both=[-1,1],fore=[-90];
const plinths=fn=>each(3,i=>{
  const a=i*2*Math.PI/3;
  return fn(230*Math.sin(a),-230*Math.cos(a),i);
});
function wheel(m){
  const n=m.choose(6,8,14);
  m.turn([0,0,0],m.near?[[-24,52],[-16,68],[16,68],[24,52]]:[[-22,68],[22,68]],n,"tyre",axle);
  if(m.far)return;
  if(m.low){
    m.drum([0,0,0],37,58,7,"brushed",axle,"hub");
    return;
  }
  m.drum([0,0,0],42,57,11,"iron",axle);
  for(const s of both){
    m.hub([s*29,0,0],38,10,s);
    m.box([s*31,21,0],[8,27,12],"brass");
  }
}
function base(m){
  const n=m.choose(7,11,18);
  if(m.far){m.drum([0,159,0],219,121,n,"slate");return;}
  m.turn([0,0,0],m.near?[[95,181],[116,211],[171,222],[190,215],[207,189],[218,185]]:
    [[94,176],[140,221],[210,187]],n,
    m.near?["iron","slate","paint","paint","brushed"]:["slate","paint"],[],"grip");
  plinths((x,z)=>{
    m.plate([x,155,z],[[-61,-10],[-57,14],[-21,35],[29,35],[61,5],[52,-11]],91,"paint",[0,-90]);
    for(const s of both){
      m.beam([x+s*36,66,z],[x+s*36,160,z-8],15,34,"iron");
      if(m.near)m.hub([x+s*45,69,z],19,7,s);
    }
    m.beam([x*.67,153,z*.67],[x,162,z],67,32,"brushed");
    if(m.near)m.drum([x,191,z-2],22,15,8,"slate",[],"hub");
  });
}
function pod(m){
  if(m.far){m.drum([0,127,0],166,186,8,"slate");return;}
  const n=m.near?18:10;
  m.turn([0,0,0],m.near?[[15,89],[38,127],[68,150],[124,155],[140,140],[150,165],[195,197],[225,194]]:
    [[20,105],[60,145],[123,150],[212,196]],n,m.near?
    ["rubber","brushed","slate","iron","zinc","paint","paint"]:["iron","slate","paint"]);
  m.turn([0,0,0],[[18,100],[41,151],[58,157],[66,139]],n,"heat",[],false);
  if(m.near){
    for(let j=0;j<8;j++)m.at([0,0,0],[0,j*45],()=>{
      m.box([0,93,-148],[45,46,25],"brushed",5);
      m.box([0,94,-161],[26,24,9],"vent");
    });
    m.drum([0,15,0],96,11,12,"heat");
  }
}
function tower(m){
  const n=m.choose(7,11,19);
  const post=m.near?
    [[199,174],[221,200],[247,199],[493,184],[508,182],[521,183],[599,178],[612,178],
     [631,171],[814,159],[834,158],[850,171],[873,168],[887,152],[922,135],[948,103],[955,76]]:
    [[201,200],[506,181],[612,178],[846,155],[883,165],[953,83]];
  m.turn([0,0,0],post,n,m.near?
    ["brushed","paint","paint","slate","pale","pale","pale","brushed","paint","paint","trim","brushed","pale","pale","pale","trim"]:
    ["paint","pale","paint","trim","pale"],[],"pale");
  m.drum([0,967,0],71,83,m.choose(5,7,12),"trim",[],"white");
  // Telemetry glass is a separate material. The moving bar passes in front.
  m.box([0,740,-152],[175,108,45],"trim",m.near?15:0);
  if(m.far)return;
  m.box([0,740,-175],[131,72,11],"glass");
  m.box([-35,756,-181],[27,7,6],"brass");
  m.box([0,340,-180],[204,189,53],"trim",15);
  for(const s of both){
    // Two sacrificial pipes sit just proud of the lower casting.
    m.tube([[s*163,242,-30],[s*200,270,-37],[s*194,444,-38],[s*161,474,-27]],m.near?13:16,m.near?7:4,"brushed");
    m.box([s*186,382,-37],[45,35,57],"paint",m.near?9:0);
    if(!m.near)continue;
    m.hub([s*207,385,-36],15,7,s);
    m.plate([s*153,733,0],[[-62,-71],[-47,83],[22,99],[53,74],[67,-50],[46,-83]],21,"paint",[0,-90]);
    m.box([s*166,746,-3],[16,73,94],"vent");
    m.drum([s*75,743,-174],6,8,6,"iron",fore,"zinc");
    m.box([s*165,546,-15],[38,24,62],"brushed",5);
    m.drum([s*44,780,-166],8,20,6,"brass",fore,"zinc");
  }
  if(!m.near)return;
  m.drum([0,838,0],172,12,19,"slate");
  m.drum([0,957,0],87,20,12,"brushed",[],"hub");
  for(const j of [-2,-1,0,1,2])m.at([0,0,0],[0,25*j],()=>{
    m.box([0,263,-196],[35,61,14],"paint",4);
    m.drum([0,267,-204],10,11,6,"brushed",fore,"zinc");
  });
  m.box([0,415,171],[132,153,42],"slate",17);
  m.box([0,415,194],[115,116,21],"vent",9);
  m.box([0,727,159],[113,181,25],"grip",6);
  m.tube([[-111,279,149],[-120,337,177],[-124,454,161],[-97,493,147]],11,6,"copper");
}
function seam(m){
  if(m.far)return;
  m.turn([0,0,0],[[600,182],[609,182]],m.near?19:11,"glow",[],false);
  // A second radio on each side, set behind the door and clear of the mast.
  for(const s of both)m.at([252*s,432,191],[0,0,-s*9],()=>{
    m.beam([-149*s,65,-122],[-34*s,65,-19],54,54,"brushed");
    const c=m.near?18:0;
    m.shell([0,0,0],[[-134,120,128,c],[91,120,128,c],[124,88,96,c]],["enamel","slate"]);
    m.box([60*s,-29,0],[9,114,78],"vent");
    m.turn([0,0,0],m.near?[[119,23],[152,23],[160,12],[274,12]]:[[119,23],[155,15],[274,12]],
      m.near?6:4,m.near?["brass","iron","slate"]:["brass","slate"]);
    m.box([0,56,-64],[70,19,7],"glow");
    if(m.near)m.box([0,-48,64],[68,73,8],"grip");
  });
}
function service(m){
  if(m.far)return;
  m.pad([0,341,-209],[161,31,137],19,7,"pale",fore);
  m.box([0,386,-229],[65,17,17],"slate",3);
  if(!m.near)return;
  m.box([0,320,-226],[101,49,9],"vent");
  for(const s of both){
    for(const t of both)m.drum([s*63,343+t*50,-225],7,6,6,"brushed",fore,"zinc");
    m.drum([s*83,330,-218],10,47,7,"iron");
  }
}
function repair(m){
  if(m.far)return;
  m.at([7,334,-209],[0,0,5],()=>{
    m.plate([0,0,0],[[-98,-64],[-78,-86],[82,-86],[98,-59],[98,82],[-93,82]],36,"trim");
    m.box([0,11,-19],[119,35,7],"stripe");
    for(const s of both)m.drum([s*74,-57*s,-21],12,17,6,"brushed",fore,"zinc");
  });
  m.drum([60,1048,310],29,58,m.near?11:6,"rubber");
  if(!m.near)return;
  // A salvaged relay attached to the rear access hatch and a spare winding.
  m.pad([-95,419,190],[139,153,98],13,9,"iron");
  m.box([-101,424,238],[85,68,10],"grip");
  m.drum([-95,448,239],21,12,7,"zinc",[90],"hub");
  m.tube([[-91,491,190],[-82,542,206],[43,588,217],[63,649,226]],12,6,"rubber");
  for(let i=0;i<3;i++)m.drum([60,1036+11*i,310],31,6,9,"iron");
}
function mast(m){
  // The antenna traverses over a dropped yoke, clear of the mast and head.
  m.box([60,661,230],[72,127,221],"trim",m.mid?18:0);
  m.drum([60,1025,310],m.far?25:19,850,m.choose(5,7,11),"brushed");
  m.beam([60,1195,310],[300,1195,310],27,25,"slate");
  m.drum([300,1243,310],18,m.far?183:90,m.choose(5,6,9),"trim");
  if(m.far)return;
  m.drum([60,659,310],47,146,m.near?11:7,"paint",[],"grip");
  m.drum([60,1194,310],28,82,m.near?11:7,"paint");
  m.drum([300,1195,310],28,37,m.near?10:6,"brushed");
  m.beam([60,1094,310],[237,1191,310],17,19,"brushed");
  if(!m.near)return;
  m.box([58,663,348],[53,91,27],"vent");
  m.tube([[71,709,332],[71,737,351],[57,994,346],[70,1165,322]],7,5,"rubber");
  m.tube([[60,597,309],[62,558,286],[57,559,221],[51,618,176]],11,6,"iron");
  for(const y of [602,708,782,968,1093,1154,1241,1414])
    m.drum([60,y,310],y<750?50:26,16,8,"zinc",[],"brushed");
  m.box([191,1197,310],[92,34,35],"paint");
  m.hub([92,1191,310],21,8);
  for(const s of both)m.drum([60+s*19,665,362],9,16,6,"zinc",[90]);
}
function yoke(m){
  m.turn([0,0,0],[[-28,20],[-19,29],[13,29],[21,19]],m.choose(5,6,10),"iron");
  if(m.mid)m.drum([0,26,0],14,63,m.near?8:6,"brushed",axle,"hub");
}
function dish(m){
  if(m.far){
    m.turn([0,0,0],[[0,22],[47,124]],8,"pale");return;
  }
  m.turn([0,0,0],m.near?
    [[-4,17],[7,43],[20,81],[41,117],[44,124],[52,123],[52,113],[37,87],[25,49],[22,15]]:
    [[-3,21],[37,114],[48,122],[50,111],[22,27]],
    m.near?17:10,m.near?["iron","pale","pale","brushed","paint","zinc","pale","pale","pale"]:
    ["pale","paint","iron","pale"],[],"slate");
  m.drum([0,64,0],7,107,m.near?7:5,"brushed");
  if(!m.near)return;
  for(let i=0;i<6;i++)m.at([0,0,0],[0,i*60],()=>{
    m.beam([0,4,20],[0,38,113],8,11,"brushed");
    m.box([0,47,119],[13,14,14],"zinc");
    if(i%2===0)m.beam([0,48,97],[0,105,1],4,4,"brushed");
  });
  m.drum([0,101,0],12,18,9,"slate",[],"brass");
}
function feed(m){
  if(m.mid)m.turn([0,114,0],[[-10,11],[5,14],[14,7]],m.near?8:5,"glow");
}
function lantern(m){
  if(m.far){
    m.drum([0,69,0],62,142,6,"amber");
    m.turn([0,0,0],[[133,76],[184,21]],6,"paint");
    return;
  }
  const n=m.near?14:8;
  m.turn([0,0,0],[[0,32],[12,72],[26,72],[34,59]],n,["slate","paint","brushed"]);
  m.turn([0,0,0],[[129,61],[137,76],[149,74],[181,23]],n,["iron","brushed","paint"],[],"white");
  m.drum([0,82,0],59,104,n,"glass");
  m.turn([0,0,0],m.near?[[36,21],[51,29],[71,40],[103,35],[126,18]]:[[29,27],[79,41],[135,25]],m.near?11:7,"glow");
  for(let i=0;i<4;i++)m.at([0,0,0],[0,45+90*i],()=>{
    m.box([0,82,60],[9,111,13],"brushed");
    if(m.near)m.box([0,35,60],[17,31,16],"zinc");
  });
  if(!m.near)return;
  m.drum([0,180,0],24,14,9,"iron",[],"hub");
  m.drum([0,38,0],31,19,11,"brass");
  m.drum([0,127,0],29,22,11,"iron");
}
function tape(m){
  if(m.far)return;
  m.box([-14,98,-58],[46,21,10],"enamel:bcac7c",0,[0,-16,-12]);
  m.tube([[5,33,-58],[14,62,-58],[-2,75,-58],[9,96,-57],[-27,134,-51]],2.8,4,"slate");
}
export const parts={tower,base,wheel,pod,seam,repair,service,mast,yoke,dish,feed,lantern,tape};
write("planet_keeper",parts);

// Ochre • long-bed rotary sifter. Four flotation wheels with overlapping
// sand cleats. The screen in sand_sifter.gd stays hollow and see-through.
// The ring, cage, screen, leaning sand and falling stream have distinct pivots.
import { write, ring, each, spin, add } from "./forge.mjs";
const both=[-1,1], axle=[0,0,-90], shaft=[90];
const wheelCenters=fn=>both.forEach(s=>both.forEach(t=>fn(s,t,s*355,t*400)));
function wheel(m){
  const profile=m.choose([[-106,177],[106,177]],
    [[-104,145],[-70,180],[70,180],[104,145],[106,81]],
    [[-94,119],[-82,159],[-59,174],[53,174],[91,156],[108,107],[108,77],[88,74]]);
  m.turn([0,0,0],profile,m.choose(7,8,12),"tyre",axle,m.choose("tyre","hub","brushed"));
  if(!m.near)return;
  m.hub([99,0,0],72,10);
  m.turn([108,0,0],[[-7,27],[8,28],[14,22]],8,["slate","zinc"],axle,"brass");
  // Sand escapes to the outside between low lugs.
  for(let i=0;i<12;i++)m.at([0,0,0],[30*i],()=>{
    m.box([0,172,0],[148,16,32],"rubber",0,[0,13]);
  });
}
function guards(m){
  for(const z of [-400,400]){
    if(m.near)m.drum([0,180,z],32,592,8,"brushed",axle);
    else if(m.mid)m.box([0,180,z],[596,58,58],"slate");
  }
  wheelCenters((s,t,x,z)=>{
    const n=m.choose(1,3,6);
    for(let i=0;i<n;i++){
      const a=-54+(i+.5)*108/n;
      m.at([x,180,z],[a],()=>{
        const len=m.far?296:2*210*Math.tan(Math.PI*.3/n)+4;
        m.box([0,210,0],[255,20,len],"pale");
        if(m.near)m.box([123*s,197,0],[13,18,len-2],"paint");
      });
    }
    if(!m.mid)return;
    // Feet overlap the chassis rails. The aft bracket steps behind the
    // rotating hoop, with enough clearance for Mk I's bent retaining ring.
    const profile=t>0?[[0,-52],[128,-52],[77,95],[6,95]]:
      [[-132,-52],[132,-52],[54,95],[-61,95]];
    m.plate([s*229,300,z],profile,30,"paint",[0,-90]);
    if(m.near){
      m.box([x,388,z],[130,10,56],"grip");
      m.box([x,283,z+t*169],[216,41,15],"rubber",0,[t*33]);
      m.box([x,314,z+t*167],[114,25,13],t>0?"amber":"stripe",0,[t*48]);
    }
  });
}
function jets(m){
  wheelCenters((s,t,x,z)=>{
    const c=[x,180,z],n=m.choose(6,9,14);
    if(m.far){m.drum(c,135,105,n,"paint");return;}
    m.turn(c,m.near?[[-55,83],[-40,125],[-12,133],[25,130],[49,98],[60,88]]:
      [[-52,105],[-18,129],[28,131],[53,85]],n,
      m.near?["brushed","slate","paint","pale","paint"]:["slate","paint","pale"],[],"vent");
    m.beam([x-s*76,206,z],[s*195,221,z],77,44,"iron");
    m.drum([x,125,z],86,19,n,"heat");
    m.turn(c,[[-52,114],[-40,127]],n,"glow",[],false);
    if(m.near){
      m.drum([x,242,z],47,15,9,"zinc",[],"hub");
      for(const d of [-1,1])m.box([x+s*121,183,z+36*d],[21,33,24],"brushed");
    }
  });
}
function body(m){
  // Chisel nose, an elevator grille under a removable access hatch.
  const tilt=[-10];
  m.pad([0,378,-311],[435,271,648],67,32,"paint",tilt);
  m.box([0,314,-633],[345,142,39],"pale",m.near?15:0,[-8]);
  m.box([0,143,-639],[762,23,207],"brushed",0,[-22]);
  m.box([0,102,-736],[791,14,33],"zinc",0,[-22]);
  m.drum([0,549,-396],84,150,m.choose(6,9,12),"slate",[],"white");
  m.turn([0,490,45],[[-74,238],[0,255],[28,235]],m.choose(8,10,16),["paint","pale"],shaft);
  m.pad([0,600,-80],[380,154,193],23,12,"pale");
  for(const s of both){
    m.box([s*191,211,40],[65,92,1250],"slate");
    if(m.mid)m.box([s*276,221,0],[145,28,444],"grip");
    if(m.near)m.box([s*342,214,0],[16,21,444],"iron");
    m.beam([s*187,223,660],[s*19,493,660],m.mid?44:59,33,"paint");
  }
  if(m.far)return;
  m.box([0,675,-80],[317,15,156],"rubber",13);
  m.box([0,316,-657],[287,83,17],"vent");
  m.box([0,203,-609],[380,75,95],"weave",0,[-22]);
  m.drum([0,490,670],64,79,m.near?12:6,"brushed",shaft,"hub");
  m.box([0,224,651],[463,69,69],"slate");
  for(const s of both){
    m.box([s*216,360,-313],[23,126,453],"pale",0,tilt);
    m.plate([s*386,147,-649],[[-97,-49],[90,25],[80,86],[-50,32]],24,"paint",[0,-90]);
    if(m.near){
      m.beam([s*257,161,-612],[s*190,232,-505],45,28,"iron");
      m.box([s*228,367,-175],[9,72,106],"vent",0,tilt);
      m.box([s*152,315,-657],[22,70,23],"amber");
      m.tube([[s*115,424,-574],[s*123,476,-535],[s*130,535,-194],[s*124,507,-158]],10,6,"brushed");
      m.tube([[s*185,245,600],[s*264,256,523],[s*268,260,139],[s*176,246,-76]],15,6,"brushed");
      m.box([s*170,225,687],[91,29,16],"amber");
      m.box([s*148,580,-176],[26,92,14],"brushed");
      m.drum([s*178,226,682],19,32,7,"slate",shaft,"hub");
      m.beam([s*137,322,677],[s*48,466,677],20,14,"zinc");
    }
  }
  if(!m.near)return;
  m.turn([0,516,-396],[[0,132],[18,119],[24,94],[38,94]],12,["paint","iron","brushed"],[],"grip");
  for(let i=-4;i<=4;i++){
    const x=i*79;
    m.box([x,141,-664],[12,12,147],"grip",0,[-22]);
    m.box([x,100,-739],[59,17,38],"iron",0,[-23]);
  }
  m.box([0,195,-654],[307,31,9],"stripe",0,[-22]);
  for(const z of [-162,2])m.box([0,681,z],[333,10,14],"zinc");
  // Return pump on the right of the bearing, with a belt under a sloped shield.
  m.drum([201,277,636],51,125,11,"paint",shaft,"hub");
  m.beam([195,274,682],[48,466,682],40,19,"rubber");
  m.beam([188,308,691],[74,455,691],53,12,"paint");
  m.box([0,225,689],[174,39,14],"stripe");
}
function strips(m){
  if(!m.mid)return;
  for(const s of both)m.box([s*229,426,-316],[7,11,428],"glow",0,[-10]);
  m.box([0,380,-653],[250,11,12],"glow");
  // Cyclone filters on the inboard steps, clear of the rotating screen.
  // Air comes in through the side slots and fine grit falls to the cones.
  for(const s of both){
    m.box([s*263,458,-60],[154,64,97],"brushed",m.near?12:0);
    const drum=m.near?[[-201,26],[-183,31],[-81,75],[75,75],[75,81],[106,81],[119,60]]:
      [[-176,23],[-75,75],[87,75],[107,61]];
    const finish=m.near?["iron","brass","enamel","iron","slate","brushed"]:
      ["brass","enamel","slate"];
    m.turn([s*340,468,-64],drum,m.near?10:7,finish,[],"hub");
    m.drum([s*340,579,-64],44,44,m.near?8:5,"slate",[],"grip");
    m.box([s*342,517,-137],[68,18,10],"glow");
    if(!m.near)continue;
    m.drum([s*340,399,-64],78,17,10,"brushed");
    m.box([s*411,474,-64],[19,104,81],"vent",5);
    m.tube([[s*340,285,-64],[s*340,268,-64],[s*304,236,-64],[s*304,214,-64]],15,7,"rubber");
    m.tube([[s*340,476,0],[s*340,475,43],[s*347,255,118],[s*296,224,118]],16,7,"iron");
  }
}
function brim(m){
  m.plate([0,0,0],[[-226,-6],[-210,9],[210,9],[226,-6]],175,"pale");
  if(m.far)return;
  m.box([0,-6,-85],[448,17,14],"brushed");
  if(m.near){
    for(const s of both){
      m.box([s*138,8,25],[45,15,108],"slate");
      for(const z of [-8,59])m.drum([s*138,17,z],11,8,6,"brushed",[],"zinc");
    }
    m.box([0,9,-39],[112,6,32],"grip");
  }
}
const steel="slate:151b20",sand="brass:d96508",bone="white:fff0c5";
function hoop(m,z,colour){
  const profile=m.near?[[-16,221],[-16,241],[-11,250],[11,250],[16,241],[16,221],[-16,221]]:
    [[-16,225],[-16,249],[16,249],[16,225]];
  m.turn([0,0,z],profile,m.near?14:8,colour,shaft,false);
}
function cage(m){
  if(m.far){
    m.drum([0,0,0],232,575,8,steel,shaft,bone);
    return;
  }
  for(const s of both)hoop(m,s*270,steel);
  for(let i=0;i<(m.near?6:4);i++)m.at([0,0,0],[0,0,i*(m.near?60:90)],()=>{
    const marked=i%(m.near?3:2)===0;
    m.box([227,0,0],[17,marked?49:26,544],marked?sand:steel);
    if(marked)m.box([237,0,162],[8,49,67],bone);
    if(m.near)m.drum([249,0,269],11,11,6,bone,axle);
  });
  for(let i=0;i<3;i++)m.at([0,0,0],[0,0,30+i*120],()=>{
    m.beam([0,0,270],[222,0,270],19,26,steel);
    if(m.near)m.box([164,0,280],[72,27,9],sand);
  });
  m.drum([0,0,280],37,63,m.near?10:6,steel,shaft,bone);
}
function tension(m){ if(m.mid)hoop(m,0,sand); }
export const parts={body,wheel,guards,jets,strips,brim,cage,tension};
write("planet_sifter",parts);

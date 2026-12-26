// Anvil • crawler with a two-link luffing arm. Angles, shoe pitch, axle
// radii and hydraulic lugs are the actual ones from scrap_cutter.gd.
// All running gear, the safety hood and the blade are independent.
import { write, ring, each, spin, add } from "./forge.mjs";
const sides=[-1,1],axle=[0,0,-90],across=[0,-90],pitch=2*Math.PI*180/8;
function bed(m){
  m.pad([0,406,0],[1035,85,1364],51,17,"slate");
  m.pad([0,550,0],[1100,250,1440],76,32,"paint");
  m.box([95,594,-731],[673,48,194],"pale",m.near?30:0,[38]);
  // Folded receiving bin, broad and genuinely open from above.
  for(const s of sides){
    m.box([460*s,819,390],[50,318,620],"paint");
    m.box([0,814,390+s*290],[875,310,50],"paint");
  }
  m.drum([250,696,-330],139,84,m.choose(5,8,13),"iron",[],"white");
  if(m.far)return;
  m.box([0,677,391],[873,17,534],"weave");
  m.box([0,557,714],[722,165,39],"vent");
  m.box([250,678,-23],[341,27,167],"vent");
  m.box([0,641,-722],[507,24,17],"iron");
  for(const s of sides){
    m.box([s*360,499,-729],[132,85,53],"slate",m.near?12:0);
    m.box([s*547,543,41],[34,111,1011],"pale");
    m.box([s*461,980,390],[74,28,675],"brushed");
    m.box([0,969,390+290*s],[881,28,68],"brushed");
    m.box([s*546,639,0],[25,25,1123],"slate");
    if(!m.near)continue;
    m.box([s*556,525,-277],[31,67,234],"vent");
    m.plate([s*559,524,335],[[-131,-38],[124,-38],[95,43],[-88,43]],22,"paint",across);
    m.box([s*570,526,326],[9,39,135],"stripe");
    m.box([s*488,824,319],[13,122,119],"iron");
    m.box([s*495,822,319],[10,93,84],"vent");
    m.box([s*444,524,714],[84,47,27],"amber");
    m.box([s*445,524,729],[65,24,8],"grip");
    for(const z of [213,415,626]){
      m.plate([s*488,823,z],[[-43,-154],[44,-154],[21,145],[-20,145]],29,"paint",across);
      m.box([s*503,821,z],[7,184,32],"brushed");
    }
    m.plate([302*s,827,703],[[-53,-148],[56,-148],[36,127],[-38,127]],38,"brushed");
    m.box([s*300,826,723],[48,175,11],"grip");
    m.drum([s*300,878,730],21,19,7,"iron",[90],"hub");
    m.box([s*315,497,-754],[12,78,16],"brushed");
  }
  if(!m.near)return;
  m.turn([250,704,-330],[[0,151],[14,155],[25,137]],14,["brushed","zinc"],[],"rubber");
  m.box([0,829,705],[335,85,14],"slate");
  m.box([0,829,714],[298,51,9],"stripe");
  for(const y of [490,535,580,625])m.box([0,y,736],[689,9,25],"brushed",0,[14]);
  m.tube([[432,560,-537],[462,659,-541],[467,709,-479],[467,706,-192],[423,633,-177]],12,5,"zinc");
  m.box([0,628,-703],[241,54,101],"paint",16,[38]);
  for(const x of [-163,12,184,353])m.drum([x,614,-728],14,31,6,"slate",[38],"zinc");
}
function lamps(m){
  if(m.mid)for(const s of sides)m.box([s*360,497,-757],[82,41,12],"glow");
}
function trim(m){
  if(m.far)return;
  for(const s of sides)m.box([s*558,639,0],[14,12,1100],"glow");
  m.box([0,641,-731],[490,12,9],"glow");
  // Folded plate safety screen and two outboard locks on the skip.
  // The raised portion is entirely aft of the drop point and the jib.
  m.plate([0,0,720],[[-379,784],[379,784],[375,1001],[291,1129],[-291,1129],[-375,1001]],
    36,"brushed");
  m.box([0,1014,741],[539,149,18],"weave");
  m.box([0,1112,720],[588,36,57],"slate");
  m.box([0,1093,750],[333,17,12],"glow");
  for(const s of sides){
    m.plate([s*462,0,0],[[295,977],[707,940],[735,1147],[514,1106]],
      59,"enamel",across);
    m.beam([s*456,1084,701],[s*280,1084,701],59,59,"iron");
    m.box([s*446,849,700],[80,350,84],"slate",m.near?12:0);
    m.drum([s*486,1015,630],64,50,m.near?10:6,"iron",axle,"hub");
    if(!m.near)continue;
    m.box([s*209,910,741],[29,284,52],"iron");
    m.box([s*433,850,747],[36,164,26],"stripe");
    m.drum([s*506,1015,630],43,26,9,"brushed",[0,0,-90*s],"hub");
    m.beam([s*518,707,353],[s*518,852,483],46,46,"iron");
    m.beam([s*518,815,450],[s*518,1015,630],24,24,"zinc");
    m.box([s*496,718,365],[117,74,87],"brushed",6);
    m.hub([s*552,718,365],23,7,s);
  }
}
function patch(m){
  if(m.far)return;
  m.at([152,506,-724],[0,0,-5],()=>{
    m.box([0,0,0],[272,137,19],"iron:ac8363");
    if(m.near){
      for(const s of sides){
        m.box([0,63*s,-10],[278,13,13],"slate");
        m.box([131*s,0,-10],[12,131,12],"brushed");
        m.drum([89*s,24*s,-14],15,12,6,"zinc",[-90],"iron");
      }
    }
  });
}
function bumper(m){
  if(m.far)return;
  m.box([0,376,-788],[1012,75,77],"brushed",m.near?16:0);
  for(const s of sides){
    m.beam([300*s,391,-779],[300*s,451,-663],55,38,"slate");
    if(m.near)m.box([375*s,382,-829],[199,33,11],"stripe");
  }
}
function tracks(m){
  m.box([0,272,0],[658,224,940],"slate");
  for(const s of sides){
    const x=s*430;
    if(m.far){
      m.plate([x,180,0],[[-726,-93],[-596,-172],[582,-172],[714,-72],[714,79],[558,169],[-615,169],[-726,72]],246,"tyre",across);
      continue;
    }
    m.box([x,183,0],[198,152,1067],"iron");
    for(const y of [26,334])m.box([x,y,0],[230,30,pitch*8],"tyre");
    if(m.near){
      for(const z of [-271,0,271]){
        m.drum([x,118,z],83,217,8,"slate",axle);
        m.hub([s*542,118,z],64,8,s);
      }
      m.box([s*534,222,0],[38,54,748],"brushed");
    }else for(const z of [-271,0,271])m.drum([x,132,z],74,211,6,"slate",[0,0,-90*s],"hub");
  }
}
function shoes(m){
  if(m.far)return;
  if(m.low){
    m.box([0,-12,0],[241,20,8*pitch],"tyre");
    // Keep a full repeat at every pitch as the straight run wraps.
    for(let i=0;i<8;i++){
      const z=pitch*(i-3.5);
      m.face([[-121,-2,z-52],[-121,0,z+52],[121,0,z+52],[121,-2,z-52]],"grip");
    }
  }else for(let i=0;i<8;i++){
    const z=pitch*(i-3.5);
    m.box([0,-10,z],[248,20,113],"grip");
  }
}
function drive(m){
  if(m.far)return;
  if(m.low){
    m.turn([0,0,0],[[-120,166],[110,166],[131,136]],8,["tyre","brushed"],axle,"hub");
  }else{
    m.drum([0,0,0],170,241,10,"tyre",axle);
    m.drum([123,0,0],136,23,11,"brushed",axle,"hub");
    m.box([137,0,0],[14,186,40],"iron");
    m.drum([142,0,0],46,23,7,"slate",axle,"brass");
    for(let i=0;i<8;i++)m.at([0,0,0],[45*i],()=>m.box([0,169,0],[249,19,113],"grip"));
  }
}
function skid(m){
  m.box([0,289,0],[641,144,834],"slate");
  for(const s of sides){
    const x=s*420;
    m.pad([x,269,0],[281,194,1458],103,47,"paint");
    if(m.far)continue;
    m.box([x,171,0],[226,44,1233],"brushed",67);
    m.box([x,151,0],[201,25,1145],"heat",52);
    m.box([s*558,265,0],[19,52,1093],"rubber");
    m.box([s*568,265,0],[11,13,989],"heat");
    if(!m.near)continue;
    for(const z of [-460,-160,160,460]){
      m.hub([s*564,265,z],46,8,s);
      m.box([x,184,z],[250,63,85],"slate");
    }
    for(const q of sides)m.box([x,256,q*724],[92,62,18],"vent");
  }
}
function turret(m){
  m.drum([0,-11,0],205,74,m.choose(6,8,13),"slate",[],"brushed");
  m.pad([0,118,44],[212,208,253],34,16,"paint");
  if(m.far)return;
  m.box([0,-26,-95],[95,156,72],"iron");
  m.drum([0,200,40],47,258,m.near?9:6,"brushed",axle,"hub");
  if(!m.near)return;
  m.hub([-128,200,40],41,8,-1);
  m.box([-105,110,46],[17,67,153],"stripe");
  m.box([0,100,171],[158,87,16],"vent");
}
function shield(m){
  if(m.mid)m.box([40,50,-196],[160,126,38],"pale",m.near?12:0,[-15]);
}
function boom(m){
  m.plate([0,0,0],[[-644,-36],[-607,64],[-321,142],[-30,91],[61,31],[40,-66],[-514,-74]],122,"paint",across);
  if(m.far)return;
  m.drum([0,0,-600],54,167,m.near?10:6,"iron",axle,"hub");
  m.box([0,130,-180],[74,97,103],"brushed");
  m.box([0,-69,-340],[89,63,86],"slate");
  m.box([0,20,-497],[131,133,96],"stripe",0,[-12]);
  if(!m.near)return;
  for(const s of sides){
    m.plate([s*62,0,0],[[-438,34],[-367,96],[-111,64],[-78,-14],[-310,-23]],11,"brushed",across);
    m.tube([[s*69,6,-48],[s*87,52,-95],[s*83,69,-325],[s*76,30,-520],[s*49,22,-557]],11,5,"rubber");
    m.box([s*77,57,-231],[36,43,27],"zinc");
    m.hub([s*85,0,-600],43,8,s);
  }
}
function stick(m){
  m.plate([0,0,0],[[-547,-27],[-502,51],[-62,71],[112,54],[175,14],[169,-65],[-482,-66]],96,"slate",across);
  m.drum([71,0,-500],64,80,m.choose(6,7,10),"paint",axle,"hub");
  if(m.far)return;
  m.drum([0,-50,140],34,125,m.near?8:5,"brushed",axle,"hub");
  m.drum([0,0,-500],32,248,m.near?10:6,"brushed",axle,"hub");
  m.box([0,0,-295],[105,127,209],"paint",8);
  if(!m.near)return;
  m.tube([[36,28,-79],[74,45,-119],[81,52,-391],[70,17,-466]],11,6,"rubber");
  m.hub([-63,-50,140],26,8,-1);
  m.box([-52,0,-294],[17,73,139],"vent");
  m.box([0,0,-395],[121,141,23],"zinc");
}
// Cross-section of the safety hood, folded around the spindle. The inner
// edge stays clear of the teeth. Only the outside lip has a salvage dent.
function hood(m,worn=false){
  const n=m.choose(4,7,13);
  const a=each(n+1,i=>Math.PI*i/n);
  const p=(x,r,t)=>[x,Math.cos(t)*r,Math.sin(t)*r];
  const row=t=>{
    const bend=worn?Math.max(0,1-Math.abs(t-1.1)*2.16):0;
    const rim=227+22*bend;
    const lip=-39-18*bend;
    return [[lip,52],[-22,52],[-22,214],[21,214],[21,52],[39,52],[39,rim],[lip,rim]].map(([x,r])=>p(x,r,t));
  };
  for(let i=0;i<n;i++){
    const u=row(a[i]),v=row(a[i+1]);
    for(const j of m.near?[0,1,2,3,4,5,6,7]:[5,6,7]){
      const k=(j+1)%8;
      m.face([u[j],u[k],v[k],v[j]],j===6?"brushed":j===7||j===5?"paint":"slate");
    }
  }
  if(m.far)return;
  for(const t of [0,Math.PI]){
    const v=row(t);
    for(const is of [[0,1,2,7],[2,3,6,7],[3,4,5,6]])
      m.face((t?is:is.reverse()).map(i=>v[i]),"iron");
  }
  if(!m.near)return;
  m.hub([-40,0,0],65,9,-1);
  for(const t of [17,118,154])m.at([0,0,0],[t],()=>{
    m.box([-41,131,0],[10,133,23],"brushed");
    m.drum([-49,170,0],12,15,6,"iron",axle,"zinc");
  });
}
function saw(m){
  m.drum([0,0,0],m.near?181:199,12,m.choose(8,13,21),"zinc",axle,"brushed");
  if(m.far)return;
  m.drum([0,0,0],51,34,m.near?9:6,"slate",axle,"hub");
  for(const a of [0,19,39,180])m.at([0,0,0],[a],()=>m.box([0,115,0],[16,61,21],"iron"));
  if(!m.near)return;
  for(let i=0;i<18;i++)m.at([0,0,0],[i*20],()=>{
    m.plate([0,0,0],[[-27,171],[17,171],[11,200],[-10,196]],17,"zinc",across);
  });
}
export const parts={bed,lamps,trim,patch,bumper,tracks,shoes,drive,skid,turret,shield,boom,stick,
  guard:m=>hood(m),bent:m=>hood(m,true),saw};
write("planet_cutter",parts);

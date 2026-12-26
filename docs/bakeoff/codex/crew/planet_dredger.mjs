// Tidewell • twin-sponson salvage launch. All measures in millimetres.
// The paint line follows the chine, above a tarred keel. Coordinates of
// floats are local to y=100, matching the tide mark in the game's worn paint.
// Cabin, hold and crane bed sit on a common deck datum on both vessel types.
import { write, each, spin, add } from "./forge.mjs";
const both=[-1,1], axle=[0,0,-90], aft=[90];
function hull(m){
  for(const s of both){
    const x=370*s;
    if(m.far){
      m.plate([x,0,0],[[-720,188],[-506,-170],[685,-170],[704,188]],239,"hull",[0,-90]);
      continue;
    }
    // The forward knuckle is much steeper at the gunwale than under the water.
    // Each band meets its neighbour exactly. No second skin to flicker.
    const rows=[
      [-188,164,1054,57,0,151],[-141,225,1146,52,0,122],
      [-40,245,1261,48,0,75],[35,247,1338,48,0,38],
      [83,246,1382,47,0,16],[161,235,1440,65,0,-9],[188,221,1430,68,0,-9]];
    if(m.near)m.shell([x,0,0],rows,["bottom","bottom","hull","pale","hull","hull"],[],null,[.29,.04,.2,.07,.14,.35]);
    else m.shell([x,0,0],[rows[0],rows[2],rows[3],rows[4],rows[6]].map(a=>a.map((v,i)=>i===3?0:v)),["bottom","hull","pale","hull"]);
    m.drum([x,14,731],34,454,m.near?8:5,"brushed");
    m.drum([x,245,711],62,72,m.near?10:5,"iron",[],"hub");
    if(!m.near)continue;
    m.turn([x,-158,740],[[-70,39],[4,57],[74,54],[74,40],[40,35]],9,["slate","iron","zinc","rubber"],aft,"vent");
    m.box([x,163,689],[154,102,65],"hull",15);
    m.box([x,195,-646],[135,26,72],"grip",9);
    // Protective forefoot and two bright fold-down lifting cleats.
    m.beam([x,178,-719],[x,33,-642],64,20,"brushed");
    m.beam([x,163,-717],[x,74,-671],21,28,"zinc");
    m.tube([[x-40,202,-659],[x-38,228,-661],[x+32,228,-661],[x+34,203,-659]],8,5,"zinc");
    m.box([s*483,125,-185],[16,43,334],"pale",0);
    m.box([s*492,124,-233],[5,29,196],"stripe");
    for(const z of [-437,95,518])m.box([s*494,77,z],[14,138,32],"iron");
  }
  if(m.mid)m.box([0,190,40],[1036,39,1356],"rubber",m.near?53:29);
}
function growth(m){
  if(m.far)return;
  // Small colonies on the shaded side of each float. Sides break the surface.
  for(const s of both)for(const [y,z,r] of [[10,-233,17],[27,-210,11],[16,-197,8],[45,217,18],[23,247,14],[14,450,11]]){
    if(!m.near && r<16)continue;
    m.turn([s*492,y,z],[[-12,r],[r*.65,r*.56]],m.near?6:4,"enamel:cab596",[0,0,-90*s],"slate");
  }
}
function bumpers(m){
  if(m.far)return;
  for(const s of both){
    const x=531*s;
    const profile=m.near?[[-96,18],[-77,37],[-54,43],[53,43],[77,37],[94,17]]:[[-83,37],[77,38]];
    m.turn([x,-126,166],profile,m.near?8:5,"rubber");
    m.beam([x,-44,166],[s*476,2,166],13,11,"iron");
    if(m.near)m.drum([x,-86,166],45,18,8,"enamel");
  }
}
function raft(m){
  if(m.far){
    m.box([0,122,0],[951,192,1460],"rubber");
    m.box([0,290,0],[1016,164,1490],"paint");
    return;
  }
  m.shell([0,0,0],[[22,816,1275,115],[65,932,1405,129],[164,977,1448,145],[227,921,1378,130]],["rubber","tyre","slate"]);
  m.box([0,31,0],[870,16,1320],"glow",105);
  m.shell([0,0,0],[[206,965,1452,103],[251,1010,1500,95],[294,1020,1504,92],[327,1020,1504,92],[374,993,1475,122]],["rubber","paint","pale","paint"]);
  if(m.near){
    for(const s of both){
      for(let i=-3;i<=3;i++)m.box([s*478,120,i*163],[25,111,21],"slate",0,[0,0,10*s]);
      for(const x of [-256,-128,0,128,256])m.box([x,120,s*714],[24,108,21],"slate",0,[-s*11]);
    }
    m.box([0,235,0],[1045,26,1532],"tyre",100);
  }
  for(const s of both){
    const c=[s*470,510,640];
    m.turn(c,[[-50,85],[-39,113],[38,113],[51,88],[-50,85]],m.near?15:9,["pale","paint","zinc","slate"],aft,false);
    m.box([s*453,396,640],[58,58,85],"paint");
    // Stator behind the blades, terminating at the central fan bearing.
    m.box([s*470,466,607],[18,108,25],"iron");
    if(m.near){
      m.drum([s*467,396,640],28,114,8,"brushed",axle,"hub");
      m.hub([s*523,396,640],22,8,s);
    }
  }
}
function fan(m){
  if(m.far)return;
  m.drum([0,0,0],27,48,m.near?9:6,"pale");
  for(let i=0;i<5;i++)m.at([0,0,0],[0,i*72],()=>{
    m.box([0,0,47],[30,9,57],"pale",0,[0,0,28]);
  });
}
function deck(m){
  m.box([0,-29,36],[989,58,1300],"trim",m.far?0:60);
  m.pad([0,76,440],[577,155,402],53,22,"pale");
  m.pad([0,156,440],[514,54,360],44,14,"paint");
  m.drum([0,205,440],103,65,m.choose(6,8,12),"iron",[],"white");
  m.drum([-200,50,-460],110,100,m.choose(6,8,12),"brushed",[],"zinc");
  m.box([0,9,-150],[502,16,402],"weave");
  for(const s of both){
    m.box([s*263,48,-150],[35,102,466],"pale");
    m.box([0,48,-150+s*215],[494,102,35],"pale");
    if(m.far)continue;
    m.box([s*383,6,-116],[142,16,631],"grip");
    if(m.low){
      m.box([s*442,121,-118],[22,25,429],"brushed");
      for(const z of [-324,87])m.box([s*442,56,z],[20,121,20],"brushed");
    }
    m.box([s*287,72,436],[11,73,202],"vent");
    if(!m.near)continue;
    m.box([s*262,99,-150],[48,12,472],"zinc");
    m.box([s*380,7,388],[108,16,283],"grip");
    m.box([s*384,16,482],[94,12,94],"brushed",14);
    m.drum([s*384,25,482],35,11,9,"zinc",[],"hub");
    m.box([s*280,86,284],[43,63,27],"amber");
    for(const z of [-329,-166,29])m.box([s*280,46,z],[27,95,29],"brushed",0,[0,0,s*10]);
    // Roll-bar around the walkways and hand irons up to the hold.
    m.tube([[s*442,1,102],[s*442,97,102],[s*442,134,61],[s*442,134,-291],[s*442,92,-338],[s*442,1,-338]],10,6,"brushed");
    m.drum([s*442,66,-114],9,134,5,"zinc");
    m.box([s*441,136,-85],[24,25,103],"amber");
    m.box([s*153,68,641],[138,77,12],"vent");
    m.box([s*218,125,635],[42,24,23],"amber");
    m.box([s*149,65,238],[77,42,19],"vent");
  }
  if(m.far)return;
  m.box([0,63,-384],[341,49,12],"stripe");
  m.box([0,115,237],[433,23,16],"brushed");
  // Stern rail and lifting steps are visible from Lumi's follow camera.
  m.box([0,9,670],[328,22,40],"grip");
  if(m.near){
    for(const s of both)m.box([s*134,-76,693],[34,188,28],"brushed");
    for(let i=0;i<2;i++)m.box([0,-70-i*79,702],[292,16,34],"zinc");
  }
  m.box([0,80,239],[163,95,18],"paint",6);
  m.drum([315,33,-525],38,76,m.near?9:5,"iron",[],"hub");
  if(!m.near)return;
  m.drum([315,73,-525],52,18,10,"zinc",[],"hub");
  m.turn([0,190,440],[[0,142],[14,147],[23,127]],13,["zinc","rubber"],[],"vent");
  m.box([0,44,645],[96,66,23],"paint",7);
  m.box([0,72,227],[104,45,14],"grip");
  for(const x of [-63,63])m.drum([x,76,224],8,17,6,"zinc",[-90]);
  m.box([27,26,-551],[127,53,104],"pale",13);
  m.drum([28,69,-555],28,53,8,"brushed",[],"amber");
  m.tube([[93,1,-528],[95,43,-550],[198,43,-550],[215,0,-550]],12,5,"iron");
}
function strip(m){
  if(m.mid)m.box([0,113,228],[416,12,15],"glow");
}
// The luffing cylinder, drop, cable, cargo and jaw rotation live in dredger.gd.
// A cantilevered lifting beam leaves a corridor down the centre for the
// swinging bucket. The knuckle, cylinder and hoses stay outboard. Only
// the two shafts cross back to the motor and the original line of hoist.
const port=-315, cylinder=-405;
// Twin salvage windlasses on the Mk III. Keep both stern thruster seats
// free for the fan units that take over on the hover chassis.
function reels(m){
  if(m.far)return;
  for(const s of both){
    m.plate([s*383,0,0],[[541,-4],[622,-4],[690,212],[615,224]],38,"brushed",[0,-90]);
    m.drum([s*389,177,651],34,72,m.near?6:4,"iron",[0,0,90*s],"hub");
    const roll=m.near?[[-72,118],[-55,118],[-55,82],[55,82],[55,118],[72,118]]:
      [[-72,118],[-55,82],[55,82],[72,118]];
    m.turn([s*484,177,651],roll,8,
      m.near?["zinc","slate","copper","slate","zinc"]:["zinc","copper","zinc"],[0,0,-90*s],m.near?"amber":"hub");
    if(!m.near)continue;
    m.drum([s*562,177,651],48,21,6,"iron",[0,0,-90*s],"hub");
    m.tube([[s*318,-4,552],[s*318,121,556],[s*318,146,625],[s*318,-4,632]],11,4,"zinc");
  }
}
function turret(m){
  m.pad([0,54,-15],[213,112,294],41,19,"paint");
  m.drum([(port+52)*.5,120,-40],39,158-port,m.choose(5,7,11),"slate",axle,"white");
  m.plate([0,48,-36],[[port-53,-40],[-62,-40],[-44,0],[port-9,66],[port-40,63]],117,"paint");
  if(m.far)return;
  m.box([0,105,77],[226,92,104],"pale",m.near?23:0);
  m.drum([cylinder*.5,40,-150],24,-cylinder,m.near?8:5,"brushed",axle);
  m.box([port,39,-120],[67,59,114],"iron");
  if(m.near)m.hub([cylinder-1,40,-150],24,7,-1);
  if(!m.near)return;
  m.box([0,102,131],[124,57,15],"vent");
  m.hub([port-53,120,-40],32,8,-1);
  for(const s of both){
    m.plate([s*82,96,-42],[[-60,-40],[-40,26],[26,60],[64,-47]],25,"paint",[0,-90]);
    m.hub([s*114,120,-40],34,9,s);
    m.tube([[s*117,69,49],[s*133,55,6],[s*125,19,-76],[s*86,18,-112]],8,5,"rubber");
  }
}
function jib(m){
  m.plate([port,0,0],[[-665,-26],[-655,29],[-472,42],[-41,55],[38,21],[46,-18],[-40,-52],[-268,-52]],78,"paint",[0,-90]);
  m.box([port*.5,0,-635],[24-port,55,60],"paint",m.near?17:0);
  if(m.far)return;
  m.box([port*.5,0,-636],[202,29,70],"stripe");
  // The end sheave is centred on the tip used by the cable animation.
  m.drum([0,0,-640],44,97,m.near?11:7,"iron",axle,"hub");
  m.drum([(port+cylinder)*.5,-40,-240],19,port-cylinder+6,m.near?8:5,"brushed",axle);
  if(m.near)m.hub([cylinder-2,-40,-240],19,7,-1);
  m.at([port,0,0],[],()=>{
    m.box([0,-46,-240],[86,46,72],"brushed");
    m.box([0,12,-491],[83,32,127],"stripe");
    m.box([0,-15,-320],[88,18,412],"slate");
    m.box([0,1,-201],[87,53,252],"pale",m.near?3:0);
    if(!m.near)return;
    m.beam([0,45,-29],[0,38,-571],23,24,"brushed");
    for(const s of both){
      m.hub([s*43,0,-635],29,8,s);
      m.hub([s*45,-52,-240],19,8,s);
      m.tube([[s*44,31,-93],[s*49,16,-151],[s*49,16,-289],[s*36,30,-373]],6,5,"rubber");
    }
    for(const z of [-340,-390,-554])m.box([0,0,z],[92,90,15],"brushed");
  });
}
function trace(m){
  if(m.mid)m.box([port+45,-15,-320],[8,11,384],"glow");
}
function grab(m){
  m.pad([0,-34,0],[106,72,168],18,8,"pale");
  if(m.far){
    // The distant workboat is baked in its idle pose. Its live winch line
    // falls below the proxy's width threshold, so retain a single lead here.
    m.drum([0,107,0],16,226,5,"rubber");
    m.box([0,-75,0],[65,38,149],"iron");
    return;
  }
  m.drum([0,-75,0],18,212,m.near?9:5,"brushed",aft,"hub");
  if(!m.near)return;
  m.drum([0,3,0],27,38,8,"brass",[],"iron");
  m.box([0,-33,-84],[62,24,12],"stripe");
}
function jaw(m){
  // A rolled scoop open on its inside. Opposite jaw uses a half-turn about Y.
  const outline=[[2,-125],[58,-124],[88,-99],[96,-60],[81,-33],[18,-4],[9,-9],[42,-37],[54,-80],[36,-108],[2,-114]];
  if(m.far){m.box([46,-65,0],[90,125,181],"brushed");return;}
  // Extrude a non-convex cheek using matching inner and outer edges.
  const a=outline.map(([x,y])=>[x,y,-90]),b=outline.map(([x,y])=>[x,y,90]);
  for(let i=0;i<a.length;i++){
    const j=(i+1)%a.length;
    m.face([a[i],a[j],b[j],b[i]],i===2?"amber":i<6?"brushed":"rubber",.3);
  }
  for(const s of both){
    m.plate([0,0,s*90],[[2,-123],[59,-123],[89,-96],[95,-57],[81,-31],[21,5],[1,-18]],10,"iron");
    if(m.near){
      m.beam([14,-9,s*97],[57,-88,s*97],16,9,"zinc");
      m.box([50,-59,s*98],[58,24,9],"stripe");
      for(const [x,y] of [[15,-21],[53,-89]])
        m.drum([x,y,s*101],10,9,6,"brushed",[90*s],"zinc");
    }
  }
  if(!m.near)return;
  m.box([91,-69,0],[11,30,176],"amber",0,[0,0,-8]);
  for(const z of [-61,0,61]){
    m.box([29,-124,z],[54,22,33],"zinc",0,[0,0,11]);
    m.box([76,-108,z],[17,36,28],"brushed",0,[0,0,-52]);
  }
}
export const parts={hull,growth,bumpers,raft,fan,deck,strip,reels,turret,jib,trace,grab,jaw};
write("planet_dredger",parts);

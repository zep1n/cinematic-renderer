// 8 pursuers, 20480 independent samples each. Draw 163840 instances with
// the existing spindrift fragment operation, depth test on, depth writes off.
vertex Drop pack(uint k[[vertex_id]],uint j[[instance_id]],constant D& g[[buffer(0)]]){
  const float2 q=float2((k<<1u)&2u,k&2u)*2.-1.;
  Drop o; o.screen=float4(2.,2.,2.,1.); o.color=float4(0.); o.uv=q;
  const float t=g.focal.z;
  if(t<3.5||t>10.099||j>=163840u)return o;
  const uint id=1u+j/20480u, index=j%20480u;
  const float4 body=g.loc[id];
  const float3 fromEye=body.xyz-g.eye;
  if(dot(fromEye,g.dir)<-3.5)return o;
  const float speed=g.rpm[id].y;
  const float2 u=particle(j+1092937u), v=particle(j+1297109u);
  const float2 m=particle(j+1807931u), n=particle(j+2098679u);
  const float2 f=particle(j+2463079u), h=particle(j+3019021u);
  const bool mist=index<624u;
  const bool red=index<84u||index>=18432u;
  const bool front=!red&&m.x<.206;
  const bool shoulder=!red&&m.x>.74;
  const float side=u.x<.5?-1.:1.;
  // Continuous lifetimes, short flashes from glancing water droplets.
  const float duration=red?(mist?.093+.053*v.x:.045+.036*v.x):
      (mist?.182+.161*v.x:.065+.090*v.x);
  const float phase=(fract(t*24.)-.5)/24.;
  const float life=fract((t-phase*(mist?0.:.79+.146*n.x))/duration+u.y);
  const float age=duration*life;
  const float impulse=age/(1.+age*(mist?5.4:3.76));
  const float sourceZ=body.z-speed*age*cos(body.w);
  const float wave=.46*sin(sourceZ*1.43+side*.93+body.x*.82)
      +.29*sin(sourceZ*.529+body.x*1.6)+.25*sin(sourceZ*3.78+side*4.23);
  const float strength=.99+.24*wave;
  float3 p;
  if(red){
    // A low, warm glancing reflection from the rear warning lamp.
    p=float3((f.x-.5)*(.32+impulse*4.75),.091+.136*f.y-impulse*(.5+1.45*v.y),
             -2.393-speed*(age-impulse*(.61+.337*h.x)));
  }else{
    const float outflow=v.y<.805?1.:-1.;
    float x=(front?.835:.799)+outflow*(.047+.151*m.y);
    float y=.012+.075*h.x*h.x;
    float z=front?1.61:-1.852;
    float carry=.11+.55*h.x;
    float vx=outflow*(.84+f.x*(outflow>0.?8.7:4.2));
    float vy=.48+f.y*f.y*(9.92-3.11*f.x);
    if(shoulder){
      float a=-.89+2.48*f.y;
      y=.357+.367*sin(a);
      z=-1.70-.369*cos(a);
      carry=.32+.52*h.x+.19*sin(a);
      vx*=.51;
      vy=(1.1+6.91*n.y)*cos(a);
    }
    x+=impulse*(vx*strength+.66*wave);
    y+=impulse*vy*strength-4.90*age*age;
    z-=speed*(age-carry*impulse);
    p=float3(side*x,y,z);
  }
  if(p.y<.002)return o;
  // Position on a locally osculating arc. rpm.w is lateral acceleration.
  // A turning car leaves the earlier portion of the wake off its current axis.
  const float lateral=g.rpm[id].w;
  float3 local=p;
  local.x+=lateral*age*(.5*age-(p.z+speed*age)/max(1.,speed));
  const float3 centre=body.xyz+turn(local,body.w);
  const float3 view=centre-g.eye;
  const float d=dot(view,g.dir);
  if(d<.50)return o;
  const float2 projected=float2(dot(view,g.rx),dot(view,g.uy))/d;
  if(abs(projected.x)*g.focal.x>1.33||abs(projected.y)*g.focal.x*g.focal.y>1.6)return o;
  const float high=smoothstep(3.,35.,g.eye.y);
  const float transmission=exp(-max(0.,d-7.)*mix(.021,.0056,high));
  float fade=smoothstep(.5,1.73,d)*smoothstep(0.,.069,p.y)
           *smoothstep(.0,.086,life)*(1.-smoothstep(.15,1.,life))
           *(1.-smoothstep(9.90,10.098,t))*strength*transmission;
  const float lx=.5+.5*cos(.26179939*(centre.z-8.));
  const float ly=.5+.5*cos(.13089969*(centre.z-20.));
  const float illumination=.54+.57*lx*lx+.19*ly;
  const float lamp=exp(-sqr(p.x/.275)-sqr((p.y-.19)/.26)-sqr((p.z+2.41)/.93));
  const float over=(side<0.?1.:.68)*illumination;
  const float rim=exp(-sqr((abs(p.x)-1.)/.256)-sqr((p.y-.50)/.42));
  float3 hue=float3(.661,.848,1.)*(red?.046:over*(.50+.70*rim));
  hue+=float3(1.,.045,.017)*(lamp*(red?1.0:.29));
  float opacity;
  float2 delta;
  if(mist){
    float radius=(.062+age*(1.65+1.09*h.y))*(red?.69:1.);
    radius=min(radius,min(.13*d,p.y*1.7+.065));
    // Shorter vertical extent close to the surface, broader wake in plan.
    delta=q*radius*float2(1.,mix(.64+.19*n.y,1.,high));
    hue*=red?.81:.302;
    opacity=fade*(red?.112:.102)*(.57+.59*n.x)*(front?.73:1.);
  }else{
    const float rad=(.00079+.0022*h.y*h.y+.00071*n.x)*(red?.84:1.);
    const float radius=max(rad,.44*d/(g.screen.z*g.focal.x));
    const float2 tangent=normalize(projected+float2(red?.14*(f.x-.45):side*.23,
                                                     red?-.41:.33*f.y-.026)+.001);
    delta=radius*(float2(-tangent.y,tangent.x)*q.x+
                  tangent*q.y*(red?3.84:1.64+1.22*f.y));
    opacity=fade*(red?.195:.514)*sqr(rad/radius)*(.43+.57*n.y);
    hue*=.52+1.63*h.x*h.x+4.75*pow(m.y,10.);
  }
  o.screen=toCamera(centre+delta.x*g.rx+delta.y*g.uy,g);
  o.color=float4(hue,saturate(opacity*SPRAY_FACTOR));
  return o;
}

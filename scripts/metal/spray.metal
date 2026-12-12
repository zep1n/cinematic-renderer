// Contact fan, tread release, diffuser wash, airborne rain. 196608 instances.
// All births use car pose history; the emitter moves on while ejected water
// loses speed to drag. Integration of position is independent of sample count.
struct Drop {float4 screen[[position]];float2 uv;float4 color;};
uint permute(uint a){
 a^=a>>16; a*=0x7feb352du; a^=a>>15; a*=0x846ca68bu; a^=a>>16; return a;
}
float2 particle(uint seed){uint n=permute(seed);return float2(n&65535u,n>>16)/65536.;}
vertex Drop droplet(uint k[[vertex_id]],uint j[[instance_id]],constant D& g[[buffer(0)]]){
 const float3 silver=float3(.67,.86,1.03);
 const float3 rearLED=float3(1.,.060,.031);
 float2 q=float2((k<<1)&2,k&2)*2.-1.;
 Drop o; o.screen=float4(2.,2.,2.,1.); o.color=0.; o.uv=q;
 float t=g.focal.z, phase=(fract(t*24.)-.5)/24.;
 float speed=g.rpm[0].y;
 float up=smoothstep(.37,1.22,g.eye.y);
 float glimmer=.9+.16*sin(t*11.42+2.71);
 float2 h=particle(j+9183),r=particle(j+69241),s=particle(j+171032);
 float2 f=particle(j+15352),m=particle(j+250192),u=particle(j+329046);
 float3 p,light;
 float alpha;
 if(j>=196608){
    // A small sheet breaks off the footprint, then curls along each
    // shoulder before the larger wake takes over.
    float side=r.y<.63?-1.:1.;
    float life=fract((t-phase*(.821+.15*u.y))*(10.+12.*m.y)+s.y);
    float age=life/(10.+12.*m.y);
    float peak=exp(-sqr((t-age-(t<3.5?1.72:11.758))*14.6))*(side<0.?1.:0.);
    float offset=.8+.393*(r.x-.5);
    float z=-1.807-age*speed*(.59+.48*u.x);
    float lane=sin(2.01*(g.loc[0].z+z)+side)*.32+sin(.87*(g.loc[0].z+z)+side)*.58;
    float dx=(r.x-.5)*(.07+age*(4.+6.*s.x+4.*lane))+.015*sin(45.*age+u.x*4.);
    float y=.004+h.x*.054+age*(.38+4.0*s.x*s.x+1.9*lane+peak*3.46);
    if(j>=234000){
       float theta=1.02+1.42*h.y;
       offset=.799+.377*(r.x-.5);
       z=-1.7-.369*cos(theta)-age*1.24;
       y=.359+.368*sin(theta)+age*(s.x*4.+1.4*lane);
       dx=age*(m.y-.47)*5.2;
    }
    float3 pt=g.loc[0].xyz+turn(float3(side*(offset+dx),y,z),g.loc[0].w);
    float3 rel=pt-g.eye;
    float d=dot(rel,g.dir);
    if(d<.28||y<0.)return o;
    float rad=.00039+.00117*u.y*u.y;
    float2 tang=normalize(float2(dot(rel,g.rx),dot(rel,g.uy))+.4*float2(side*dx,y-.1));
    float2 dv=rad*(float2(-tang.y,tang.x)*q.x+tang*q.y*3.41);
    o.screen=toCamera(pt+g.rx*dv.x+g.uy*dv.y,g);
    float lum=.18+1.18*pow(f.x,3.)+10.1*pow(m.x,14.);
    float envelope=(1.-smoothstep(.15,1.,life))*smoothstep(0.,.18,life)*smoothstep(.28,.8,d);
    float strength=(j>=234000?2.46:.84)*glimmer*(1.-.69*up);
    o.color=float4(silver*lum*(.8+.32*lane)*strength*(side<0.?1.:.63),saturate((.21+.23*peak)*envelope*SPRAY_FACTOR));
    return o;
 }
 if(j<131072){
    bool mist=j<1536,tail=(j>=115000)||(mist&&j<270);
    bool crown=!tail&&((j>=79900)||(mist&&j>1260));
    bool forward=!tail&&(j%6==0);
    float side=h.x<.56?-1.:1.;
    float duration=mist?.139+.128*h.y:(tail?.028+.038*h.y:.052+.069*h.y);
    // Specular glints have short duty cycles, while suspended spray
    // catches the entire shutter. Keep distance along the moving track.
    float dt=phase*(mist?.0:mix(.793,.959,m.x));
    float life=fract((t-dt)/duration+r.x),age=life*duration;
    float past=age*40.;
    uint a=uint(past);
    float4 axle=mix(g.past[a],g.past[a+1],fract(past));
    float z=axle.z-dt*speed;
    float rough=.50*sin(1.97*z+side)+.28*cos(.67*z)+.22*sin(5.2*z+side);
    float wave=.66*sin(z*3.5+side)+.34*sin(z*8.6+s.x);
    float surge=side<0.&&!forward?exp(-sqr((t-dt-age-(t<3.5?1.72:11.75))*14.1)):0.;
    float intensity=.86+.27*rough+.29*wave+1.5*surge;
    float wet=.93+.11*wave+.15*rough+.50*surge;
    float shine=.67+.33*sqr(.5+.5*cos(.289*z+.22));
    float drag=age/(1.+age*(mist?7.:3.3));
    float3 local;
    if(tail){
       // Thin sheets from wet diffuser strakes and the rear warning lamp.
       float center=(f.y-.5)*(r.y<.43?.17:.94);
       float x=center+(s.x-.5)*(.009+drag*4.)+.03*age*wave;
       float height=mix(.051,.208*(1.-.29*abs(2.*center)),u.x);
       float y=height+drag*(s.y*3.6-4.88)-4.9*age*age;
       float along=-2.371+speed*(.76+.22*u.y)*drag;
       local=float3(x,y,along);
       float away=sqr(x/.157)+sqr((y-.222)/.19)+sqr((age-.008)/.037);
       float red=exp(-away*1.16)*(.46+.65*u.x)+.067*exp(-away*.23);
       light=rearLED*red*(mist?.92:3.87)+silver*(mist?.049:.127)*shine;
       intensity=.86+.21*wave;
    }else{
       // Flank jets squeeze outwards at contact. A smaller sheet stays
       // on the rotating shoulder and is atomised near the top of the tyre.
       float outflow=step(.185,r.y);
       float x=.798+(2.*outflow-1.)*(.01+.203*f.y)+.026*(m.y-.5);
       float launch=.006+.097*u.y*u.y;
       float bearing=-1.743-.135*s.y;
       float vx=(outflow>.5?1.33+11.35*s.x:-.53-5.8*s.x);
       float vy=.35+s.y*s.y*(12.3-3.2*s.x);
       float carry=.13+.55*u.x;
       if(crown){
          float theta=-.93+2.6*s.y;
          launch=.357+.363*sin(theta);
          bearing=-1.70-.365*cos(theta);
          x=.80+(outflow>.5?1.:-1.)*(.153+.05*f.y);
          vx*=.51;
          vy=cos(theta)*(1.12+10.46*u.y);
          carry=.38+.51*u.x+.31*sin(theta);
       }
       x+=drag*(vx*wet+.76*wave);
       float height=launch+drag*vy*wet-4.90*age*age;
       float along=bearing+carry*speed*drag;
       if(forward){along+=3.46;x+=.041;}
       local=float3(x*side,height,along);
       // Left floodlight backlights the upper sidewall; the lower
       // plume is lit by the more diffuse light reflected off the street.
       float rim=exp(-sqr((x-.993)/.205)-sqr((height-.53)/.41));
       float outer=smoothstep(.74,1.06,x);
       float scatter=(side<0.?1.:.51)*(.090+.36*outer+2.09*rim);
       scatter*=glimmer*(1.-up*(forward?.19:.49))*(1.+.66*surge);
       if(forward)scatter*=1.54;
       light=silver*scatter*shine*(mist?.51:1.23);
       light+=rearLED*.32*exp(-sqr(x/.31)-sqr((height-.19)/.21));
       if(crown)intensity*=.48;
    }
    if(local.y<-.008)return o;
    float3 ctr=axle.xyz+turn(local,axle.w);
    float d=dot(ctr-g.eye,g.dir);
    if(d<.37)return o;
    float fade=smoothstep(.0,.040,life)*(1.-smoothstep(.16,1.,life));
    fade*=smoothstep(.37,1.01,d)*smoothstep(-.008,.068,local.y);
    if(mist){
       float size=(.037+age*(1.36+1.12*m.x))*(tail?.62:1.)*(1.+.31*surge);
       size=min(.183*d,size);
       p=ctr+size*(g.rx*q.x+g.uy*q.y*(.54+.32*m.y));
       alpha=(tail?.085:.161)*fade*intensity*(.54+.46*f.x);
    }else{
       float radius=(.00044+.00091*m.y*m.y+.00037*u.x)*(tail?.77:1.);
       float3 rel=ctr-g.eye;
       float2 away=float2(dot(rel,g.rx),dot(rel,g.uy))/d;
       float2 shape=normalize(away+float2(side*.21,s.y*.29-.12));
       if(tail)shape=normalize(float2(.47*(s.x-.5)+.32*away.x,-1.));
       float2 offsets=radius*(q.x*float2(-shape.y,shape.x)+q.y*shape*(tail?7.2:2.32));
       p=ctr+g.rx*offsets.x+g.uy*offsets.y;
       alpha=min(.95,(tail?.128:.49)*fade*intensity*(.37+.63*f.x));
       light*=.51+1.95*f.x*f.x+8.0*pow(m.x,13.);
    }
 }else{
    // World-space rain advected by a crosswind; the camera travels
    // through the field. Projected streaks include radial expansion.
    float tz=t-phase*(.55+.34*h.y);
    float2 rig=(g.past[0].xz-g.past[1].xz)*40.;
    float z=g.eye.z+fract(h.x-(g.eye.z-phase*rig.y+.64*tz)/21.)*21.;
    float y=fract(r.x-tz*(.66+.43*f.x))*8.5;
    float x=axis(z-phase*rig.y)+(fract(r.y+tz*.086)-.5)*18.+phase*rig.x;
    float3 ctr=float3(x,y,z);
    float3 rel=ctr-g.eye;
    float d=dot(rel,g.dir);
    if(d<.70||d>23.)return o;
    float2 away=float2(dot(rel,g.rx),dot(rel,g.uy))/d;
    float2 drift=away*speed*.045+float2(3.29,-(7.1+4.5*f.x));
    float2 tangent=normalize(drift+.0001);
    float radius=(.00041+.000145*d)*(.37+.76*s.y);
    float len=min(.133,.006+.0082*length(drift));
    float2 offsets=radius*q.x*float2(-tangent.y,tangent.x)+q.y*tangent*len;
    p=ctr+g.rx*offsets.x+g.uy*offsets.y;
    float beam=.195+1.75*exp(-sqr((x-axis(z)+3.45)/3.90))*(.54+.46*pow(.5+.5*cos(.274*z),2.));
    light=silver*beam*(.61+3.9*pow(m.x,8.));
    alpha=(.110+.316*s.x)*smoothstep(.70,3.4,d)*(1.-smoothstep(11.,21.,z-g.eye.z))*smoothstep(.0,.24,y);
 }
 o.screen=toCamera(p,g);
 o.color=float4(light,saturate(alpha*SPRAY_FACTOR)*(1.-smoothstep(6.,14.,g.eye.y)));
 return o;
}
fragment half4 spindrift(Drop v[[stage_in]]){
 half w=saturate(half(1.-dot(v.uv,v.uv)));
 return half4(half3(v.color.rgb),half(v.color.w)*w*w);
}

#include <metal_stdlib>
using namespace metal;
struct D {
 float3 eye,rx,uy,dir;
 float4 focal,screen,fx;
 float4 loc[9],susp[9],rpm[9],past[114];
};
struct Node {float3 point,normal;float4 opt;float2 tex;uint rgb;int part;};
struct Surface{
 float4 out[[position]];float3 p,n,model,base;float2 uv;float4 mat;
 int car[[flat]];int part[[flat]];
};
constexpr sampler surfaceMap(filter::linear,mip_filter::linear,address::repeat);
constexpr sampler screenMap(filter::linear,address::clamp_to_edge);
constexpr sampler titleMap(filter::linear,mip_filter::linear,address::clamp_to_zero);
float sqr(float x){return x*x;}
float3 turn(float3 p,float a){float s=sin(a),c=cos(a);return float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s);}
float2 rotate2(float2 p,float a){float c=cos(a),s=sin(a);return float2(c*p.x-s*p.y,c*p.y+s*p.x);}
float4 toCamera(float3 p,constant D& g){
 float3 a=p*float3(1,g.focal.w,1)-g.eye;
 float z=dot(a,g.dir);
 return float4(g.focal.x*float2(dot(a,g.rx),g.focal.y*dot(a,g.uy))+g.screen.xy*z,z*1.000053-.064,z);
}
float axis(float z){return -25.5*cos(.016*(min(z,427.35)-231.));}
float bend(float z){return .408*sin(.016*(min(z,427.35)-231.));}
float tunnel(float z){return smoothstep(243.,254.,z)*(1.-smoothstep(395.,406.,z))+smoothstep(834.,843.,z)*(1.-smoothstep(1067.,1075.,z));}
float2 dice(float2 uv){
 float3 v=fract(float3(uv.xyx)*float3(.1471,.1217,.1063));
 v+=dot(v,v.zxy+32.76);return fract((v.xy+v.yx)*v.zx);
}
float rand1(float2 u){return dice(u).x;}
float cellNoise(float2 x){
 float2 a=floor(x),p=smoothstep(0.,1.,fract(x));
 return mix(mix(rand1(a),rand1(a+float2(1,0)),p.x),mix(rand1(a+float2(0,1)),rand1(a+1),p.x),p.y);
}
vertex Surface geometry(constant D& g[[buffer(0)]],device const Node *nodes[[buffer(1)]],constant int& car[[buffer(2)]],uint i[[vertex_id]]){
 Node node=nodes[i];Surface o;
 float3 p=node.point,n=node.normal;
 o.model=p;o.mat=node.opt;o.uv=node.tex;o.part=node.part;o.car=car;
 o.base=float3((node.rgb>>16)&255,(node.rgb>>8)&255,node.rgb&255)/255.;
 if(car>=0){
   float4 tr=g.loc[car],sp=g.susp[car];
   if(node.part!=0){
     bool front=node.part>2;
     float3 hub=float3((node.part%2==1?-1.:1.)*(front?.835:.8),.36,front?1.76:-1.70);
     p-=hub;float angle=g.rpm[car].x;
     p.yz=rotate2(p.yz,angle);n.yz=rotate2(n.yz,angle);
     float steer=front?sp.w:0.;p=turn(p,steer)+hub;n=turn(n,steer);
     p.y=max(.001,p.y-.003);
   }else{
     float stress=1.-smoothstep(.49,.855,abs(p.x));
     float factor=p.y>.61?1.:stress;
     p.y+=factor*(sp.x+sp.y*p.z+sp.z*p.x);
     n.yz=rotate2(n.yz,-sp.y);n.xy=rotate2(n.xy,sp.z);
   }
   if(car==0&&o.mat.w==1){
      if(node.rgb==0xff6907u)o.base=float3(CAR_RED,CAR_GREEN,CAR_BLUE);
      if(node.rgb==0xff8a0au)o.base=float3(TRIM_RED,TRIM_GREEN,TRIM_BLUE);
   }
   if(car>0&&o.mat.w==1&&o.base.y<.73){
      const float3 liveries[5]={float3(.12,.47,.72),float3(.85,.89,.91),float3(.021,.57,.46),float3(.56,.023,.15),float3(.24,.22,.35)};
      o.base=liveries[(car-1)%5];
   }
   p=turn(p,tr.w)+tr.xyz;n=turn(n,tr.w);
 }
 o.p=p;o.n=n;o.out=toCamera(p,g);return o;
}
struct Sky{float4 out[[position]];float2 st;};
vertex Sky skydome(uint i[[vertex_id]]){
 float2 u=float2((i<<1)&2,i&2);
 return {float4(2*u-1,1.,1.),u*2.-1.};
}

float seamX(float2 st);
float3 lampPos(float z, float side) {
 float v=side*7.75*rsqrt(1.+sqr(bend(z)));
 return float3(axis(z)+v,side>0?10.5:11.,z-bend(z)*v);
}
float3 skywash(float3 ray,constant D& g){
 float3 c=mix(float3(.036,.059,.079),float3(.001,.003,.005),smoothstep(.05,.49,ray.y));
 float3 E=g.eye*float3(1,g.focal.w,1);
 float cloud=0.;
 for(int j=0;j<3;j++){
    float3 light=lampPos(8.+(floor((g.eye.z-8.)/24.)+1.+j)*24.,-1.)-E;
    float len=length(light);
    float3 dir=light/len;
    float ang=saturate(dot(dir,ray));
    float gaussian=pow(ang,60.)*.115+pow(ang,450.)*.305+pow(ang,1800.)*.66;
    cloud+=gaussian*min(.78,370./(len*len))+.014*pow(ang,8.);
 }
 return c+float3(.678,.867,1.)*cloud;
}
fragment half4 clouds(Sky sky[[stage_in]],constant D& g[[buffer(0)]]){
 float3 ray=normalize(g.dir+(g.rx*sky.st.x+g.uy*sky.st.y/g.focal.y)/g.focal.x);
 ray.y*=g.focal.w;
 if(g.fx.x==0){
    float f=seamX(sky.out.xy/g.screen.zw);
    return half4(half3(f<.244?float3(.018,.061,.081):f<.419?float3(.29,.365,.437):float3(.166,.254,.307)),1.);
 }
 return half4(half3(skywash(ray,g)),1.);
}
float3 air(float3 c,float3 p,float dist,constant D& g){
 float high=smoothstep(2.,68.,g.eye.y);
 float far=1.-smoothstep(7.1,10.45,g.focal.z);
 float sigma=mix(.031-.018*far,.00455,high);
 float atten=exp(-max(0.,dist-2.9)*sigma);
 float highFog=smoothstep(5.,42.,g.eye.y);
 if(highFog>0.){
    // Airborne mist scatters light from the bank facing into the rain.
    float track=abs(p.x-axis(p.z))/sqrt(1.+sqr(bend(p.z)));
    float pool=exp(-sqr(track/14.))*exp(-sqr(p.y/18.));
    float under=mix(.98,.67,smoothstep(13.,46.,track));
    c*=mix(1.,under+.37*pool,highFog);
    float light=pow(max(.001,.5+.5*cos(.261799*(p.z-8.))),1.4);
    c+=highFog*pool*(float3(.013,.045,.058)*(.34+.62*light));
    c+=highFog*float3(.038,.172,.412)*exp(-sqr((track-7.34)/1.07)-sqr(p.y/5.3))*(.31+.18*light);
    if(p.y<.121&&track<7.27)c+=highFog*float3(.015,.036,.056)*(.18+.89*light);
 }

 float3 delta=normalize(p-g.eye*float3(1,g.focal.w,1));
 float3 fog=skywash(delta,g);
 fog=mix(fog,float3(.0045,.013,.024)+float3(.003,.005,.009)*saturate(p.y/60.),high);
 if(highFog>0.){
    float2 axisXZ=float2(axis(p.z),p.z);
    float y=clamp((g.eye.y-11.)/(max(.1,g.eye.y-p.y)),0.,1.);
    float3 inter=mix(g.eye,p,y);
    float centerZ=round((inter.z-8.)/24.);
    float halos=0.;
    for(int j=-1;j<2;j++){
       float3 a=lampPos(8.+24.*(centerZ+j),-1.);
       float3 b=lampPos(20.+24.*(centerZ+j),1.);
       float3 dl=a-g.eye,dr=b-g.eye;
       float xl=length(cross(delta,dl)),xr=length(cross(delta,dr));
       float mask=smoothstep(-11.,2.,dist-dot(dl,delta));
       halos+=mask*(.292*exp(-sqr(xl/2.))+.045*exp(-sqr(xl/6.5)));
       halos+=smoothstep(-11.,2.,dist-dot(dr,delta))*(.15*exp(-sqr(xr/1.7))+.04*exp(-sqr(xr/4.9)));
    }
    float2 airpos=mix(g.eye.xz,p.xz,.43);
    float veil=cellNoise(airpos*.044+float2(g.focal.z*.26,0.));
    fog+=highFog*(float3(.54,.78,1.)*halos+float3(.015,.023,.033)*sqr(veil));
 }


 return mix(fog,c,atten)+float3(.018,.027,.036)*smoothstep(5.,40.,dist)*smoothstep(.16,.72,delta.y);
}
float shadow(float3 p,constant D& g){
 float a=1.;
 for(int j=0;j<9;j++){
   float4 tr=g.loc[j];if(abs(tr.z-p.z)>5.5)continue;
   float3 q=turn(p-tr.xyz,-tr.w);
   float oc=exp(-sqr(q.x/1.03)-sqr(q.z/2.55));
   float tyre=exp(-sqr((abs(q.x)-.81)*4.1)-sqr((abs(q.z)-1.73)*2.05));
   float lip=exp(-sqr(q.x*1.23)-sqr((q.z-2.5)*3.));
   a*=max(.022,1.-1.28*oc-.93*tyre-.58*lip);
 }
 return a;
}

//LINK_pre
//LINK_city
//LINK_set
//LINK_car
fragment half4 material(Surface i[[stage_in]],constant D& g[[buffer(0)]],texture2d<float> mask[[texture(0)]],texture2d<float> noise[[texture(1)]],texture2d<float> detail[[texture(3)]],float3 bary[[barycentric_coord]]){
 float3 ray=g.eye*float3(1,g.focal.w,1)-i.p;
 float d=length(ray);float3 v=normalize(ray),n=normalize(i.n);if(dot(n,v)<0)n=-n;
 int k=int(i.mat.w+.5);
 if(g.focal.w<0.&&i.p.y<0.)discard_fragment();
 float3 b=pow(i.base,float3(2.16));
 float3 c;
 if(g.fx.x==0&&seamX(i.out.xy/g.screen.zw)<.419){
    if(k==8)discard_fragment();
    if(k==33&&d>9)discard_fragment();
    return half4(half3(sketch(i.out.xy/g.screen.zw,bary,b,n,v,i.p,d,i.car,g)),1.);
 }
 if(i.car>=0){
    if(k==8)discard_fragment();
    c=wetCar(i,n,v,b,k,g,noise,detail,mask);
 }else if(k>=51)c=cityColor(i,n,v,b,k,g,noise);else c=setLight(i,n,v,b,k,g,noise);
 if(g.fx.x==0){
     float3 coat=pow(saturate(1.35*c/(.66+c)),.4545);
     float3 daylight=i.car>=0?i.base*(.49+.43*saturate(n.y+.38)):float3(.245,.314,.361)*(.42+.44*saturate(n.y+.45));
     return half4(half3(.61*coat+.39*daylight),1.);
 }
 return half4(half3(air(c,i.p,d,g)),1);
}
//LINK_asphalt
//LINK_spray
//LINK_pack
kernel void take(texture2d<half,access::read> src[[texture(0)]],texture2d<half,access::read_write> sum[[texture(1)]],constant float4& p[[buffer(0)]],uint2 k[[thread_position_in_grid]]){
 half4 c=p.y<.5?half4(0):sum.read(k);sum.write(c+half(p.x)*src.read(k),k);
}
kernel void smear(texture2d<half> src[[texture(0)]],texture2d<half,access::write> dst[[texture(1)]],constant float4& opts[[buffer(0)]],uint2 k[[thread_position_in_grid]]){
 float2 px=1./float2(dst.get_width(),dst.get_height());float2 st=(float2(k)+.5)*px;
 half3 c=src.sample(screenMap,st).rgb*.2h;
 for(int i=0;i<4;i++){
    float2 d=float2(i<2?-1:1,(i&1)?1:-1);
    c+=src.sample(screenMap,st+px*d*.65).rgb*.125h;
    c+=src.sample(screenMap,st+px*float2(d.x+d.y,d.x-d.y)*.58).rgb*.075h;
 }
 if(opts.x<.5)c=max(half3(0),c-.106h);
 dst.write(half4(c,1),k);
}

//LINK_glass

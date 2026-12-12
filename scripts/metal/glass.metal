kernel void grade(texture2d<half> src[[texture(0)]],texture2d<half> g1[[texture(1)]],texture2d<half> g2[[texture(2)]],texture2d<half> g3[[texture(3)]],texture2d<half> g4[[texture(4)]],texture2d<half> g5[[texture(5)]],texture2d<half> g6[[texture(6)]],depth2d<float,access::read> depth[[texture(7)]],texture2d<half> paper[[texture(8)]],texture2d<float> word[[texture(9)]],texture2d<half,access::write> dst[[texture(10)]],constant float4& opts[[buffer(0)]],uint2 k[[thread_position_in_grid]]){
 float2 px=1./float2(dst.get_width(),dst.get_height());
 float2 st=(float2(k)+.5)*px;
 float t=opts.y;
 float2 sc=(st-.5)*2.;
 float2 uv=st-.0084*sc*(dot(sc,sc)-.5);
 float2 aspect=float2(.5625,1.);
 float3 fog=float3(.71,.863,1.);
 float scatter=SPRAY_FACTOR*exp(-sqr((t-11.877)/.096));
 // Hits on a physical front element, each with its own arrival and
 // streak velocity. A dry centre allows the small wing lettering to read.
 float2 offset=0.;
 float washing=0.;
 float rimWet=0.;
 for(int j=0;j<4;j++){
   float z=float(j);
   float age=max(.0,t-11.80-z*.036);
   float2 shift=float2(.045+.033*z,-.055+.099*sin(z*51.9));
   float2 pos=st-float2(.37,.56);
   float adv=age*age*(.62+.57*z);
   float2 loc=(pos+shift*age)/(1.+adv);
   loc*=float2(1.77778,1.)*(j==0?6.5:j==1?11.3:j==2?18.8:26.);
   float2 cell=floor(loc);
   float2 random=dice(cell+z*38.2);
   float2 pn=dice(cell*1.27-z*24.01+4.);
   float swing=dot(pos,pos)*1.7;
   float arrival=11.795+.15*pn.x+.027*z;
   if(random.x<.12)arrival=10.38+pn.x*1.41;
   float since=t-arrival;
   float alive=smoothstep(-.002,.018,since)*(1.-smoothstep(.088+.12*random.y,.35+.46*random.y,since));
   if(alive<.001||random.x>.53)continue;
   float2 q=fract(loc)-.19-random*.61;
   float2 dir=normalize(pos+float2(-.25,-.065));
   float2 l=float2(dot(q,dir),dot(q,float2(-dir.y,dir.x)));
   l.x/=(1.11+min(.94,since*3.77));
   float b=dot(l,l);
   float r=.045+.104*pn.y*pn.y;
   float ds=b/(r*r);
   float visible=.26+.74*smoothstep(.025,.187,swing);
   float zone=exp(-sqr((st.x-.275)/.35))+.17;
   float power=alive*visible*zone*SPRAY_FACTOR;
   float shell=exp(-ds*1.6);
   float amount=shell*power;
   offset-=q*.13*amount*(1.-.10*z);
   washing+=amount;
   rimWet+=power*exp(-sqr((ds-.61)/.6))*smoothstep(-.11,.10,q.y+q.x*.32);
 }
 uv+=offset;
 float3 base=float3(src.sample(screenMap,uv).rgb);
 float2 fringe=.000205*sc*dot(sc,sc);
 base.r=src.sample(screenMap,uv+fringe).r;
 base.b=src.sample(screenMap,uv-fringe).b;
 float zz=depth.read(uint2(saturate(uv)*(1./px-1.)));
 float dist=.064/max(.00001,1.000053-zz);
 float focus=t>13.1?max(.71,opts.z):opts.z;
 float blur=min(.006,abs(1./dist-1./focus)*.00295)+scatter*.00072;
 float3 bokeh=0.;
 float rand=rand1(float2(k)*.897+fract(t*1.81)*21.);
 if(blur>.00018){
   const int N=17;
   for(int k1=0;k1<N;k1++){
     float angle=2.399963*k1+rand*6.28;
     float2 off=aspect*float2(cos(angle),sin(angle))*blur*sqrt((k1+.51)/N);
     bokeh+=float3(src.sample(screenMap,uv+off).rgb);
   }
   base=mix(base,bokeh/float(N),.81*smoothstep(.00018,.00115,blur));
 }
 float3 bloom=float3(g1.sample(screenMap,uv).rgb)*.055+float3(g2.sample(screenMap,uv).rgb)*.058+float3(g3.sample(screenMap,uv).rgb)*.069+float3(g4.sample(screenMap,uv).rgb)*.069+float3(g5.sample(screenMap,uv).rgb)*.103+float3(g6.sample(screenMap,uv).rgb)*.17;
 float3 c=base+bloom*mix(float3(.51,.63,.71),float3(.54,.33,.27),smoothstep(.029,.14,bloom.r-bloom.b));
 c+=saturate(bloom.r-bloom.b)*float3(.12,-.128,-.095);
 c+=float3(g6.sample(screenMap,uv).rgb)*.177*fog*float3(.67,.74,.79);
 float dive=smoothstep(3.48,3.71,t)*(1.-smoothstep(6.8,8.,t));
 if(dive>.0){
   float2 u=uv*float2(1.778,1.);
   float veil=cellNoise(4.6*u+float2(3.41*t,-1.32*t));
   float3 spread=float3(g6.sample(screenMap,uv).rgb);
   float fog=.81+.28*veil;
   c+=dive*(.32*spread+.44*bloom)*fog;
   c*=1.+dive*.17;
 }
 float3 mist=float3(g5.sample(screenMap,uv).rgb);
 float2 disp=st-float2(.24,.53);
 float cloud=exp(-dot(disp*float2(1.1,.87),disp)*8.)*scatter;
 c=mix(c,c*.18+.62*float3(src.sample(screenMap,uv+offset).rgb)+.12*mist+fog*.037,.82*saturate(washing));
 c+=rimWet*(fog*.038+bloom*.86);
 c+=fog*(.018*cloud+.014*washing)+cloud*.24*mist;
 c=max(.00054,(c-.0020)*(1.076-.143*dot(sc,sc)));
 c=pow(c,float3(.454545));
 float3 high=.653+.347*(1.-exp(-max(c-.653,0.)*2.88));
 c=mix(c,high,step(.653,c));
 c=c*float3(.988,1.013,1.036)+.009;
 float luma=dot(c,float3(.29,.63,.08));
 float contrast=1.-.22*exp(-sqr((luma-.165)/.196));
 c=c*contrast+.005;

 c+=.034*(rand-.5)*(.39+sqrt(saturate(c)));
 if(SHOW_INTRO&&t<2.77)c=soak(c,st,t,paper,float(dst.get_width()));
 c*=smoothstep(-.021,.117,t);
 if(abs(t-3.5)<.195)c*=smoothstep(.011,.139,abs(t-3.5));
 if(SHOW_SLATE&&t>14.38){
    c*=1.-smoothstep(14.40,14.527,t);
    if(t>14.503){
       float power=smoothstep(14.503,14.584,t);
       float2 at=(st-.5)*float2(1.,.5625)/(float2(.229,.229*440./2048.)*(1.+.017*exp(-10.*(t-14.50))))+.5;
       float mark=word.sample(titleMap,at,level(1.4)).r;
       c=mix(float3(.009,.012,.017),float3(.988,.981,.949),power*mark);
    }
 }
 dst.write(half4(half3(saturate(c)),1),k);
}

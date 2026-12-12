// Four versions of the same lens and scene. The final sweep uses the actual
// illuminated road and mist to wet the workprint ahead of the contact fan.
float seamX(float2 st) {return st.x+.11475*(st.y-.5);}
float3 sketch(float2 st, float3 bary,float3 base,float3 n,float3 v,float3 p,float d,int car,constant D& g){
  float x=seamX(st);
  float3 face=bary/max(fwidth(bary),.000001);
  if(x<.244){
    float ink=1.-smoothstep(.015,.82,min3(face.x,face.y,face.z)*1920./g.screen.z);
    float3 tone=car==0?float3(1.,.34,.092):float3(.35,.753,.93);
    float3 col=float3(.031,.082,.097)+ink*tone*(.36+.73*exp(-d*.033));
    if(p.y<.005)col+=.137*exp(-d*.12)*tone*step(.984,fract(p.z*.9));
    return col;
  }
  float light=saturate(dot(n,normalize(float3(-.31,.84,-.52))));
  float occ=car>=0?.36+.64*smoothstep(.01,.7,p.y):1.;
  float shine=pow(saturate(dot(reflect(-v,n),normalize(float3(-.58,.82,.33)))),30.);
  float3 a=float3(.87,.89,.91)*(.46+.49*light)+.122*shine;
  if(p.y<.001) a=float3(.52,.575,.62)*(.44+.56*shadow(p,g));
  float depth=exp(-max(d-4.,.0)*.021);
  return mix(float3(.29,.365,.437),a*occ,depth);
}
float3 soak(float3 c,float2 st,float t,texture2d<half> plate,float width){
  float x=seamX(st);
  float3 clean=float3(plate.sample(screenMap,st).rgb);
  float seam=min3(abs(x-.244),abs(x-.419),abs(x-.593))*width;
  float line=(1.-smoothstep(.00066,.00113,seam/width));
  float edge=1.-smoothstep(.001,.0021,seam/width);
  float3 paper=x<.593?clean:c;
  paper=mix(paper,float3(.05,.06,.07),.54*edge);
  paper=mix(paper,float3(.995,.57,.255),line);
  float2 q=(st-float2(.635,.731))*float2(1.31,.92);
  float time=(t-1.08);
  float2 flow=q/(.77+.19*max(0.,time));
  float2 n=flow*float2(6.,5.)+float2(.73,1.95)*time;
  float ang=atan2(q.y,-q.x+.001), r=length(q);
  float lobe=cellNoise(float2(ang*5.,2.13*time));
  float w=.53*cellNoise(n)+.245*cellNoise(n*2.21)+.155*cellNoise(n*6.01)+.07*cellNoise(n*14.8);
  float reach=.88*time-.054+.42*(w-.50)+(.20*lobe-.09)*r-.025*q.y;
  float from=r-reach;
  float wet=1.-smoothstep(-.051,.046,from);
  float light=dot(c,float3(.21,.68,.11));
  float flash=smoothstep(.39,.8,light);
  float spray=smoothstep(.995,1.52,t)*smoothstep(.33,.79,light)*smoothstep(.1,.47,st.y);
  float3 water=mix(paper,c,saturate(wet+spray*(1.-smoothstep(.01,.47,from))));
  float turbulence=exp(-sqr(from/.105))*smoothstep(1.04,1.5,t);
  float2 at=st*float2(1.778,1.);
  float sparkle=cellNoise(float2(ang*139.,(r-.61*time)*88.));
  float vapor=pow(saturate(w+.21*sparkle),3.)*.44+.32*flash;
  water+=float3(.64,.848,.96)*vapor*turbulence*(1.-step(.595,x));
  water+=float3(.6,.81,1.)*turbulence*pow(sparkle,9.)*.66;
  float leak=smoothstep(.57,1.15,t)*(1.-smoothstep(1.55,2.2,t))*smoothstep(.68,.82,st.y);
  water=mix(water,c,leak*.8*smoothstep(.11,.52,c.r-.86*c.b));
  return mix(water,c,smoothstep(2.48,2.75,t));
}

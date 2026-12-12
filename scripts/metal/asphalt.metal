fragment half4 tarmac(Surface i[[stage_in]],constant D& g[[buffer(0)]],texture2d<float> noise[[texture(1)]],texture2d<float> mirror[[texture(2)]],float3 bary[[barycentric_coord]]){
 float3 p=i.p; float3 V=normalize(g.eye-p);float d=distance(g.eye,p);
 if(g.fx.x==0){
  float2 st=i.out.xy/g.screen.zw;
  if(seamX(st)<.419)return half4(half3(sketch(st,bary,float3(.3),float3(0,1,0),V,p,d,-1,g)),1.);
  return half4(half3(float3(.183,.224,.255)*(.41+.59*shadow(p,g))),1.);
 }
 float off=(p.x-axis(p.z))*rsqrt(1.+sqr(bend(p.z)));
 float2 u=float2(off,p.z*1.026);
 float4 tr=g.loc[0];
 // Dual scale water. Near the surface the caustic reflection is visible
 // during a fraction of the shutter while the paving continues past.
 float shutter=(fract(g.focal.z*24.)-.5)/24.;
 float2 motion=(g.past[0].xz-g.past[1].xz)*40.*shutter;
 float2 soil=float2(off-.91*(motion.x-bend(p.z)*motion.y),u.y-(.84-.31*smoothstep(.37,1.,g.eye.y))*motion.y);
 float2 ripple=(soil+.008*float2(sin(soil.y*37.+soil.x*70.),cos(soil.x*77.+soil.y*20.)))*float2(.094,.115);
 float4 film=noise.sample(surfaceMap,ripple);
 float4 ripple2=noise.sample(surfaceMap,ripple*float2(2.1,1.93)+.037);
 float4 quilt=noise.sample(surfaceMap,ripple*float2(.22,.36));
 float w=.57*film.x+.25*quilt.r+.18*ripple2.z;
 float glint=pow(saturate((.27*quilt.y+.45*film.y+.28*ripple2.w)*1.35),5.);

 float3 h=turn(p-tr.xyz,-tr.w),v=turn(V,-tr.w);
 float3 ice=float3(.68,.852,1.);
 float3 red=float3(1.,.042,.015);
 float2 st=i.out.xy/g.screen.zw;
 float2 a=noise.sample(surfaceMap,u*.041).xy-.5;
 float4 b=noise.sample(surfaceMap,u*float2(.152,.228))-.5;
 float4 grit=noise.sample(surfaceMap,u*.422)-.5;
 float2 large=noise.sample(surfaceMap,u*float2(.009,.0031)).xy-.5;
 float lane=cellNoise(u*float2(2.7,.67));
 float pools=cellNoise(u*float2(1.03,.42));
 float road=mix(lane,pools,.58)+large.x*.29;
 float chill=smoothstep(.31,.77,road);
 float2 norm=.23*large+.56*a+.86*b.xy+.7*grit.xy;
 float2 rough=norm*(1.34-.84*chill);
 float fres=pow(1.-saturate(V.y),3.5);
 float shadowing=shadow(p,g);
 float sk=exp(-sqr((abs(h.x)-.8)/.215)-sqr((h.z+2.)/1.48));
 float2 uv=st+rough*float2(.036,.112);
 float3 reflected=mirror.sample(screenMap,uv).rgb;
 reflected=min(reflected,float3(.63,.66,.69));
 float3 roadtone=ice*(.005+.022*chill)*(.84+.14*lane+.11*grit.x);
 float fleck=1.75*pow(saturate(.45+.40*a.y+.68*b.z+.24*grit.y+.24*large.y),4.)+.06;
 float3 c=roadtone+reflected*(.088+.56*fres)*(.38+.59*chill);
 float3 R=reflect(-V,normalize(float3(.135*rough.x,1.,.087*rough.y)));
 float z=8.+floor((g.eye.z-8.)/24.)*24.;
 for(int j=0;j<4;j++){
   float3 L=lampPos(z+24.*j,-1)-p;
   float3 other=lampPos(z+12.+24.*j,1)-p;
   float dg=dot(R,normalize(L)),od=dot(R,normalize(other));
   float rim=pow(saturate(dg),113.)*.36+pow(saturate(dg),615.)*3.32+.21*pow(saturate(od),115.);
   c+=ice*rim*(.23+fres)*(.25+fleck*.6)*.52*smoothstep(.03,.44,abs(h.x));
 }
 c*=shadowing*(1.-.46*sk)*(.34+.81*fleck+.34*large.y)*(.41+.12*w+2.47*glint);
 c+=ice*shadowing*(.003+.056*glint)*(.17+.88*chill)*(.25+.51*fres);

 float lift=smoothstep(3.,78.,g.eye.y);
 if(g.focal.z>=3.5&&g.focal.z<10.5){
    float edge=abs(off);
    float lip=(1.-smoothstep(.05,.133,abs(edge-6.5)));
    float dashed=(1.-smoothstep(.037,.079,abs(edge-3.61)))*smoothstep(.53,.58,fract(.133*p.z));
    float stripe=1.-smoothstep(.025,.07,abs(edge-6.28));
    float watt=.27+.53*pow(.5+.5*cos(.261799*(p.z-8.)),2.);
    float3 paint=ice*(lip+.71*dashed)+float3(.055,.34,1.)*stripe;
    float progress=saturate(1.-smoothstep(9.81,10.47,g.focal.z));
    float glimmer=pow(.5+.5*cos((p.z-.27*off)*.2617994),3.);
    c+=progress*(ice*(.008+.057*glimmer)*(.19+.74*chill)+float3(.014,.103,.442)*exp(-sqr((edge-5.94)/.88))*(.12+.37*glimmer)*(.25+glint))*shadowing;
    c+=lift*float3(.057,.112,.138)*pow(glimmer,3.)*shadowing*(.23+.88*glint);
    c+=progress*ice*lift*.33*dashed;

    c+=paint*(.021+.12*lift)*watt*shadowing*(1.-smoothstep(9.67,10.43,g.focal.z));
    c+=ice*lift*(.012+.037*watt)*(.41+.61*chill)*shadowing;
    for(int j=1;j<9;j++){
       float4 at=g.loc[j];if(abs(p.z-at.z)>11.)continue;
       float3 q=turn(p-at.xyz,-at.w);
       float zt=-q.z-2.4;
       if(zt<-.18)continue;
       float3 view=turn(V,-at.w);
       float dx=q.x+zt*view.x/min(-.19,view.z)+.123*rough.x;
       float wide=.099+.105*max(0.,zt);
       float refl=exp(-sqr(dx/wide))+.22*exp(-sqr((abs(dx)-.405)/wide));
       c+=float3(.89,.026,.006)*(1.+lift*2.52)*refl*exp(-zt*.77)*smoothstep(-.18,.32,zt)*(.21+1.72*glint);
    }
 }
 float ds=-h.z-2.387;
 if(ds>-.12){
    float dx=h.x+ds*v.x/min(v.z,-.16);
    float width=.051+.071*min(ds,3.);
    float spread=.111+.189*min(2.,max(ds,0.));
    float xx=dx+rough.x*spread*.42+large.y*.031+spread*(w-.5)*1.64;
    float patch=exp(-sqr(xx/width));
    float tail=exp(-sqr(xx/(width*3.38)));
    float wings=exp(-sqr((abs(xx)-.424)/(.061+.19*min(ds,2.))));
    float wave=saturate(.33+large.y*.18+.42*b.w+.42*a.x+.31*grit.x);
    float flow=(.51+.38*lane+.47*wave)*(1.31-.25*chill)*smoothstep(-.07,.28,ds);
    float on=exp(-max(ds-.18,0.)*.63);
    float spreadlit=glint*glint*1.7+.021+.26*wave;
    c+=float3(1.,.048,.016)*flow*on*spreadlit*(patch*(.21+4.9*pow(wave,4.))*3.73+.083*tail+.018*wings);
    c+=float3(1.,.094,.024)*exp(-sqr(dx/.62))*glint*glint*.155*flow*on;

 }
 c+=ice*.004*smoothstep(.2,.54,V.y)*(.32+fleck);
 float bleach=.5+.5*cos(.284*p.z);
 float stripe=exp(-sqr((abs(off)-4.91)*2.6))*pow(bleach,3.);
 c+=ice*stripe*(.043+.19*glint)*(.28+.64*lane)*shadowing;
 return half4(half3(air(max(float3(.0026,.0032,.0038),c),p,d,g)),1);
}

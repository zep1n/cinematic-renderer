// In study mode only, the approved wet finish is used as a material swatch. Flap graphics are
// registered on the actual wing skin. No screen-space plate in the render.
#if USE_STUDY
float2 referenceUV(float3 m) {
  float stress=m.y>.61?1.:1.-smoothstep(.49,.855,abs(m.x));
  m.y+=stress*(.00120-.00727*m.z+.02233*m.x);
  float3 a=m-float3(-.82254,.28264,-3.96726);
  float dep=dot(a,float3(.21874,.15416,.96353));
  return float2(.5)+1.28082*.5*float2(dot(a,float3(.97577,-.02970,-.21677)),-1.776833*dot(a,float3(-.00480,.98760,-.15692)))/dep;
}
float3 wingUV(float3 p,texture2d<float> atlas){
  float x=p.x/.66,e=x*x;
  float h=saturate((p.y-.781-e*.103+.032*sqr(e*e))/(.216-.036*e));
  float2 uv=referenceUV(p)*float2(1672,941);
  float tx=(uv.x-1114.)/337.;
  float top=180.4+tx*8.4-25.6*tx*tx-4.*pow(abs(tx),4.);
  float bot=327.6+tx*5.8-29.*tx*tx;
  float v=h*(1.075-.075*h);
  float2 pixel=float2(clamp(uv.x,769.,1390.),mix(bot-2.,top+3.5,v));
  float3 c=atlas.sample(screenMap,pixel/float2(1672,941)).rgb;
  return pow(c,2.2);
}
#endif
float3 wetCar(Surface i,float3 n,float3 v,float3 b,int k,constant D& g,texture2d<float> noise,texture2d<float> atlas,texture2d<float> logo){
  float3 q=i.model,p=i.p;
  if(k==9)return float3(.0027,.0024,.003);
  if(i.mat.z>4.)return float3(17.,1.49,1.11);
  if(i.mat.z>.1&&k!=17)return float3(.105,.0014,.0016);
  float3 N=turn(n,-g.loc[i.car].w),V=turn(v,-g.loc[i.car].w);
  float t=g.focal.z;
  float2 s=q.xy+q.z*float2(-.418,.68);
  float4 micro=noise.sample(surfaceMap,s*.455);
  float4 bands=noise.sample(surfaceMap,s*float2(.16,.009));
  float4 runoff=noise.sample(surfaceMap,(q.xy+q.z*float2(.5,.1))*float2(.322,.063));
  float3 axisT=float3(.70,.873,1.);
  float3 red=float3(1.,.041,.014);
  float3 cold=float3(.69,.86,1.);
  float damp=cellNoise(s*float2(62.,21.));
  float wrinkles=cellNoise(s*float2(205.,31.))-.5;
  float rim=pow(1.-saturate(dot(v,n)),3.3);
  float3 R=reflect(-v,n);
  float a=.5+.5*cos((p.z-8.)*(6.2831853/24.));
  float key=.51+.47*a+.21*pow(.5+.5*cos(p.z*.39),2.);
  float driver=.36+.58*pow(.5+.5*cos((p.z-17.)*.2617994),3.);
  float3 light=0;
  float3 mirror=0;
  float wrap=0.;
  float3 nr=normalize(n+(.032+.055*damp)*(micro.xyz-.5)+float3(.055*wrinkles,.025*wrinkles,0.));
  float3 rr=reflect(-v,nr);
  float z0=8.+floor((p.z-8.)/24.+.5)*24.;
  for(int j=-1;j<=1;j++){
    float3 L=lampPos(z0+24.*j,-1)-p;
    float fall=196./(dot(L,L)+14.);
    L=normalize(L);
    float nl=saturate(dot(nr,L));
    float broad=pow(saturate(dot(L,rr)),29.);
    float sharp=pow(saturate(dot(L,rr)),278.);
    light+=cold*(nl+.09)*fall*.156;
    mirror+=cold*fall*(.061*broad+2.5*sharp)*smoothstep(-.08,.15,dot(nr,L));
    wrap+=fall*saturate(dot(v,-L)*.76+.48);
  }
  float3 lv=turn(rr,-g.loc[i.car].w);
  float3 fill=cold*(.006+.020*saturate(.62+.62*lv.y));
  float trackstrip=exp(-sqr((lv.y-.16*abs(lv.x))/.07));
  float overhead=exp(-sqr((lv.y-.87*abs(lv.x))/.12));
  float reflected=0.19+.81*pow(.5+.5*cos(.2618*(p.z-8.+8.*lv.z/max(.064,abs(lv.x)))),3.);
  mirror+=cold*reflected*(.064*trackstrip+.13*overhead);
  mirror+=float3(.015,.075,.17)*exp(-sqr((lv.y-.065*abs(lv.x))/.026))*(.2+.8*driver);
  float wetMask=mix(1.,.63+pow(runoff.z,3.)*2.,.4);
  float occ=.21+.79*smoothstep(.026,.59,p.y);
  float3 c=0.;
  if(k==3){
    // Wet tyres: longitudinal channels, damp rubber lobes, revolved scuffs.
    float X=abs(q.x)-(i.part>2?.835:.8);
    float w=X/(i.part>2?.155:.195);
    float tread=1.-smoothstep(.815,.989,abs(w));
    float2 pat=float2(X*5.15,q.y*.94+q.z*.74);
    float scuff=noise.sample(surfaceMap,pat*float2(.088,.042)).x;
    float stripes=cellNoise(float2(575.*X,.8))*.58+.42*cellNoise(float2(X*264.,3.));
    float slick=cellNoise(float2(X*72.,7.));
    float groove=1.-smoothstep(.022,.085,abs(fract(4.6*w)-.5));
    float heel=smoothstep(.53,.99,abs(w));
    float grain=(.4+1.05*stripes)*(.42+.86*slick)*(.71+.55*scuff);
    float shine=grain*(1.-.75*groove*tread);
    float worldHeight=(p.y-.36)/.36;
    float belt=exp(-sqr((worldHeight-.31)/.24));
    float grazing=pow(1.-saturate(dot(n,v)),2.3);
    c=float3(.0037,.0047,.006)*(.69+grain*.64)+shine*axisT*(.0025+.032*belt*key+.002*driver)*(.52+.48*tread);
    c+=mirror*shine*.059;
    float skim=smoothstep(.35,1.,worldHeight)*(.021+1.03*pow(saturate(worldHeight),92.));
    float lip=pow(saturate(1.-dot(v,n)),5.3)*(.82+.33*stripes);
    float back=smoothstep(.18,.85,worldHeight);
    float film=cellNoise(float2(X*389.,q.y*32.+q.z*30.));
    float rimScatter=exp(-sqr((w-.893)/.123)-sqr((worldHeight-.84)/.33));
    float glints=smoothstep(.14,.9,slick)*pow(film,3.)*1.72;
    c+=axisT*(.32+.9*key)*(.8+.3*driver)*(.001+glints*.07+back*(.03*glints+pow(back,4.)*.33*glints))*(.44+.53*(-q.x));
    c+=axisT*(.62*lip*back+rimScatter*1.46*glints)*(.38+.68*wrap)*(q.x<0.?1.:.41);

    float backlit=.17+.55*saturate(-q.x+.3);
    c+=axisT*(.008+.094*grazing+skim*(.21+.42*wrap)*backlit*shine)*(.6+.4*grain);
    c+=axisT*(.024+grazing*.31)*smoothstep(.8,.99,w)*smoothstep(.17,1.,worldHeight)*backlit*shine;
    float wells=pow(smoothstep(.21,.92,cellNoise(float2(X*330.,12.34))),2.)*(.28+2.76*pow(scuff,3.));
    float crown=smoothstep(.41,1.,worldHeight);
    float si=.45+.40*cos(.263*p.z-2.+w*.38);
    c*=.64+.18*scuff;
    float3 uvw=turn(p-g.loc[i.car].xyz,-g.loc[i.car].w);
    float tyrephase=fract(g.focal.z*24.)-.5;
    float angle=atan2(uvw.y-.357,uvw.z+(i.part>2?-1.76:1.7));
    float2 tireWet=float2(uvw.x*.358,(angle+g.rpm[i.car].x-tyrephase*g.rpm[i.car].y*.095)*.0068359);
    float2 filmic=noise.sample(surfaceMap,tireWet).xy;
    float3 rd=turn(v,-g.loc[i.car].w);
    float lit=smoothstep(-.75,.35,N.y);
    float reflection=pow(saturate(.5+.50*N.y),3.)*exp(-sqr((N.z+.43)/.53));
    float outerEdge=exp(-sqr((w-.897)/.086))*saturate(.61+q.x*(-.58));
    float highlight=pow(saturate(filmic.x*.71+filmic.y*.41),8.);
    c+=cold*(.21+1.16*key)*(.52+.48*abs(rd.z))*(.003+.40*highlight*reflection+.97*outerEdge*(.21+4.8*highlight)*crown)*lit;

    float glist=pow(saturate(worldHeight),6.)*pow(saturate(stripes*1.27),7.);
    float sparkle=1.9*pow(saturate(.68*scuff+.58*slick),5.);
    c+=cold*.91*rimScatter*pow(saturate(w+.04),10.)*(.09+.95*glist+.87*sparkle)*(.5+.69*key)*(q.x<0.?1.:.23);
    c+=cold*pow(crown,2.)*sparkle*saturate(glist)*.24;

    c+=cold*crown*(.64*rimScatter+.01+.81*pow(crown,5.))*wells*(q.x<0.?1.:.51)*(.64+.86*si);
    c*=.111+.889*smoothstep(.001,.32,p.y);
    return c;
  }
  if(i.car==0&&k==1&&q.z<-2.25&&q.y>.757&&(!USE_STUDY||b.g<.6)){
     float e=sqr(q.x/.66);
     float h=saturate((q.y-.781-e*.103+.032*sqr(e*e))/(.216-.036*e));
     #if USE_STUDY
     float3 tint=wingUV(q,atlas);
     #else
     // Distances on the actual wing surface; the word follows its camber.
     float2 uv=float2(.5+q.x/.885,.5+(.5-h)*1.24);
     float mark=logo.sample(titleMap,uv).r;
     float streak=.76+.18*runoff.z+.07*bands.y+.12*wrinkles;
     float vignette=.76+.24*smoothstep(.02,.55,h);
     float3 ink=dot(b,float3(.2126,.7152,.0722))>.57?float3(.008,.012,.017):float3(.91,.90,.86);
     float3 tint=mix(.59*b+.005,ink,mark)*streak*vignette;
     // Small, edge-lit beads and rivulets in flap coordinates.
     float2 grain=q.xy*float2(446.,325.)+q.z*float2(11.7,2.65);
     float2 bead=fract(grain)-.5;
     float2 jitter=dice(floor(grain)+15.31);
     float beadMask=step(.69,jitter.y);
     float relief=dot(bead,bead)*mix(11.,73.,jitter.x);
     float specular=exp(-relief)*beadMask;
     float wetLine=pow(cellNoise(q.xy*float2(285.,9.)+float2(.45,3.5)),5.);
     tint*=1.-.39*specular-.28*wetLine;
     tint+=cold*(.031*pow(damp,3.)+.039*pow(micro.x,6.)+.33*specular*key+.075*wetLine);
     #endif
     float highlight=pow(saturate(h),85.);
     float fall=.78+.22*key+.094*sin(.326*p.z+4.*q.x)+.052*sin(p.z*.63-3.*q.x);
     c=tint*fall*mix(float3(1.,.89,.74),float3(.91,.97,1.),smoothstep(.3,.6,tint.g));
     c+=cold*highlight*(.26+2.5*key)*(.4+.86*runoff.g)*(.15+.74*exp(-sqr((q.x+.19)*2.4)));
     c+=.14*mirror;
     c+=.052*pow(damp,4.)*driver*cold;
  }else{
     float carbon=k==2?1.:0.;
     float weave=sin((s.x+s.y)*1430.)*sin((s.y-s.x)*1350.);
     float shadow=1.-.73*(1.-smoothstep(.19,.97,abs(q.x)))*(1.-smoothstep(.26,.85,p.y))*smoothstep(.41,1.5,-q.z);
     float oc=shadow*occ;
     float paint=k==1?1.:0.;
     float reflectedSky=pow(saturate(n.y+.06),4.);
     float3 diffuse=b*(.04+.18*paint+.67*light+.03*key);
     float3 spec=mirror*(.39+.56*i.mat.y)+fill*(.092+1.33*rim+.16*reflectedSky);
     c=diffuse+spec*(1.+carbon*weave*.095)*wetMask;
     c+=axisT*(.059+.039*wrap)*rim*(.35+.65*bands.r);
     c=c*oc+float3(.0019,.0021,.0026);
     if(k==1&&b.g>.64)c*=.85;
     #if USE_STUDY
     // Calibrated, clamped patina detail only. Avoid transferring the lamp,
     // cast lettering or exhaust onto a surface that lies behind it.
     float2 uv=referenceUV(q);
     float3 patina=atlas.sample(screenMap,uv).rgb;
     float3 dirt=pow(patina,2.2);
     if(i.part==0&&k!=1&&q.z<-1.72&&patina.r<.78&&patina.b<.82){
        float mask=smoothstep(1.76,2.255,-q.z);
        float edge=smoothstep(.38,.48,abs(q.x))*smoothstep(.39,.53,q.y);
        float diffuser=1.-smoothstep(.302,.37,q.y);
        float visc=max(diffuser,edge);
        float3 film=min(dirt,float3(.095,.119,.14));
        c=mix(c,film*(.66+.45*key)+.53*c+mirror*.23,mask*visc*.74);
     }
     #endif
     if(q.y>.308&&q.y<.50&&abs(q.x)<.079&&q.z<-2.144){
       float heat=smoothstep(-.58,.68,sin(108.*q.z+1.));
       c=(c+axisT*.057*saturate(n.y))*mix(float3(.52,.71,1.),float3(1.23,.91,.61),heat);
     }
     float brightness=.23+.76*key;
     float contacts=pow(saturate(1.-dot(n,v)),5.);
     float diffuser=1.-smoothstep(.30,.35,q.y);
     float spark=pow(saturate(nr.y*.77-.52*nr.x),5.)*pow(micro.x,3.);
     float directional=pow(saturate(dot(nr,normalize(float3(-.46,.62,-.44)))),18.);
     if(q.z<-.95&&k!=1){
        c+=axisT*(.45+.61*driver)*(.14+.85*occ)*(.65*spark+.073*directional+.073*contacts)*(.53+.57*damp);
        c*=.66+.27*smoothstep(.29,.85,damp);
        c+=axisT*(.5+key)*(.3+.7*occ)*.15*pow(saturate(n.y),4.)*pow(bands.x,4.);
        if(q.z<-2.08&&q.y<.32&&k==2)c*=.38+.3*runoff.g;

        if(k==0)c+=axisT*(.04+.4*spark)*saturate(n.y)*i.mat.y;
     }
     float3 emitter=float3(0,.24,-2.395);
     float lamp=exp(-5.3*distance(q,emitter))*(.03+.22*rim);
     float marker=exp(-14.*distance(float3(abs(q.x),q.yz),float3(.428,.748,-2.32)));
     c+=red*(lamp*.65+marker*.083)*(.32+1.17*wrinkles*wrinkles+runoff.y);
  }
  // Tiny lens-like surface droplets with bright and dark edges. Coordinates
  // are in body space so they stay attached when the camera banks.
  float sparkle=0.;
  float2 gp=q.xy+q.z*float2(-.42,.51);
  for(int layer=0;layer<2;layer++){
    float2 xy=gp*(layer==0?115.:237.)+layer*19.5;
    float2 j=dice(floor(xy)+float2(5.,2.));
    float2 d=(fract(xy)-.215-.57*j);
    d.y*=.59+.29*j.y;
    float radius=.044+.175*j.x*j.x;
    float inDrop=step(.57,j.y)*(1.-smoothstep(.63,1.1,length(d)/radius));
    float glint=exp(-dot(d/radius+float2(.26,.36),d/radius+float2(.26,.36))*10.);
    c*=1.-inDrop*.43;
    float pr=pow(saturate(1.-dot(n,v)),2.);
    sparkle+=inDrop*(.023+glint*(.21+key+.45*driver)+.22*pr);
  }
  c+=sparkle*cold*(.12+.76*occ)*(.18+.66*wrap+.58*key)*(k==1?.59:.75);
  if(k==17)c+=b*i.mat.z*.29;
  if(k==41)c=cold*(.008+.017*key+pow(saturate(nr.y*.69-.72*nr.x),3.)*(.23+.34*key)+.087*driver*pow(rim,.67))+mirror;
  if(k==1&&b.g>.64)c=c*(.7+.48*damp)+sparkle*.37;
  if(i.part==0&&k!=1&&q.y>.31&&q.z<-.38&&q.z>-2.185&&q.y<.815){
    // Flashed edges of suspension components against the wet carbon.
    float3 vr=reflect(-v,n);
    float3 gl=turn(vr,-g.loc[i.car].w);
    float up=pow(saturate(gl.y*.88-gl.x*.475),21.);
    float longline=pow(saturate(1.-abs(gl.y-.4)),38.);
    float occ=smoothstep(.295,.64,p.y);
    float spec=pow(saturate(dot(normalize(float3(-.763,.51,.397)),gl)),96.);
    c*=.67;
    c+=cold*(.14+.65*occ)*(.37*up+spec*.73+.13*longline)*(.39+.97*runoff.x);
    c+=cold*(.058+.6*key)*(.18+rim)*smoothstep(.48,.57,abs(q.x))*.3;
  }
  #if USE_STUDY
  if(i.part==0&&q.z<-1.71&&k!=1){
    float2 duv=referenceUV(q);
    float3 swatch=atlas.sample(screenMap,duv).rgb;
    float m=dot(swatch,float3(.25,.65,.1));
    float3 fine=swatch-atlas.sample(screenMap,duv,level(2.)).rgb;
    float spread=1.-smoothstep(.06,.26,abs(swatch.r-swatch.b));
    float pattern=.6*pow(saturate(m+.21),7.)+.89*pow(saturate(fine.g),1.32);
    c+=cold*pattern*spread*(.24+.75*key)*smoothstep(.27,.66,q.y)*(1.-smoothstep(.94,1.06,q.y));
  }

  #endif
  if(k!=1&&q.z<-1.49&&q.y<.96){
     float shift=cellNoise(s*float2(51.,2.02));
     float2 wet=(s+float2(.0035*shift,.0016*t))*float2(227.,27.);
     float filament=pow(cellNoise(wet),6.);
     c=c*(1.-.46*filament)+cold*(.017+.071*damp)*filament*(.29+rim*1.4+.46*N.y*N.y);
  }
  if(i.car>0&&k==1&&q.z<-2.24&&q.y>.76)c+=b*.32;
 float high=smoothstep(4.,55.,g.eye.y);
  if(i.car==0 && k==1)c+=high*b*1.61;
  if(i.car!=0 && k==1)c+=high*b*.48;
  if(i.car!=0 && k==1&&q.z<-2.24&&q.y>.76){
     float stripe=1.-smoothstep(.024,.029,abs(abs(q.x)-.396));
     c+=stripe*float3(.27,.28,.25)+.036*runoff.y;
  }
  return max(c,float3(.0012));
}

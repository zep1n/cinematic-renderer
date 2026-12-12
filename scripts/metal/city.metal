// Wet reinforced concrete, powder-coated steel, punched screens and glass.
float3 cityColor(Surface i,float3 n,float3 v,float3 b,int k,constant D& g,texture2d<float> noise){
    float3 p=i.p;
    float3 cold=float3(.68,.871,1.);
    if(k==56)return b*i.mat.z*2.5;
    float height=smoothstep(-3.,68.,p.y);
    float3 R=reflect(-v,n);
    float top=smoothstep(.36,.88,n.y);
    float2 wall=float2(p.x*.89+p.z*.95,p.y);
    float2 uv=mix(wall,p.xz,top);
    float wet=cellNoise(uv*float2(.36,.14));
    float4 corr=noise.sample(surfaceMap,uv*float2(.041,.076));
    float rough=saturate(.32*wet+.23*corr.b+.27*corr.r+.18*cellNoise(uv*.74));
    float fresnel=pow(1.-saturate(dot(n,v)),4.);
    float3 c=b*cold*(.025+.059*height+.11*top)*(.22+.88*rough);
    float side=(p.x-axis(p.z))*rsqrt(1.+sqr(bend(p.z)));
    float sx=abs(side);
    float cadence=.5+.5*cos((p.z-8.+(side>0.?12.:0.))*.2617994);
    float fill=pow(cadence,2.)*exp(-sqr((sx-10.)*.079)-sqr((p.y-11.)*.061));
    float edge=exp(-sqr((sx-12.)*.148)-sqr((p.y-.5)*.149));
    float glint=pow(saturate(dot(R,normalize(float3(-.46,.81,.21)))),15.);
    float ao=.226+.774*smoothstep(-4.,11.,p.y);
    c+=cold*(.011+.098*fill+.021*edge)*(.48+.52*rough)*(.49+.81*top);
    c+=cold*(.18+1.15*rough)*(fresnel*.07+.036*glint)*(k==52?2.1:.56);
    if(k==51||top>.65){
        float2 cell=fract(uv*float2(.284,.118));
        float2 joint=min(cell,1.-cell);
        c*=.67+.33*smoothstep(.001,.019,min(joint.x,joint.y));
        float2 axis=uv*float2(.741,.387);
        float2 p0=fract(axis)-.5;
        float pool=.67*wet+.33*corr.g;
        float sky=pow(saturate(dot(R,normalize(float3(-.34,.91,.22)))),9.);
        c+=cold*(.012+sky*.142)*smoothstep(.16,.73,pool);
        c+=cold*step(.984,dice(floor(axis)).x)*exp(-13.*dot(p0,p0))*.133;
        if(p.y<-.43)c*=.293;
    }else if(k==53||k==54){
        float industrial=k==54?1.:0.;
        float2 q=wall*float2(.474,.277);
        float2 e=abs(fract(q)-.5);
        float2 ij=floor(q);
        float2 rnd=dice(ij);
        float sector=rand1(float2(floor(ij.x/6.),ij.y));
        float rooms=step(.691,sector)*step(.41,rnd.y);
        float2 antialias=min(float2(.2),fwidth(q)*.51);
        float2 h=mix(float2(.43,.348),float2(.397,.111),industrial);
        float2 pane=1.-smoothstep(h-antialias-.018,h+antialias+.018,e);
        float glass=pane.x*pane.y;
        float lamp=(.08+pow(rnd.x,2.)*.46)*rooms*(.44+.56*sector);
        float3 tint=mix(float3(.43,.74,1.),float3(1.,.76,.53),smoothstep(.72,.89,sector)*rnd.x);
        float tintShift=step(.986,rand1(ij.yx+2.94));
        tint=mix(tint,float3(.95,.17,.46),tintShift);
        float caustic=pow(.5+.5*cos(.141*p.z+.29*p.x),8.);
        c+=glass*(lamp*tint*(.38+.62*fract(q.y))+.014*cold*caustic+.02*cold*height);
        c*=.83+.17*smoothstep(.03,.086,abs(fract(q.y)-.06));
        c+=float3(.004,.024,.061)*edge*(.4+rough)*(.24+.76*cadence);
    }else if(k==55){
        float foil=.5+.5*cos(p.y*23.);
        c*=.27+.67*foil;
        c+=cold*.024*pow(foil,8.)*rough;
    }
    float haze=smoothstep(.4,60.,g.eye.y);
    float2 stamp=float2(floor(p.x/28.),floor(p.z/25.));
    float3 hue=mix(float3(.032,.22,.59),float3(.87,.025,.194),smoothstep(.56,.75,rand1(stamp)));
    if(top>.68){
       float3 tint=mix(float3(.105,.38,.65),float3(.76,.055,.152),smoothstep(.74,.93,wet));
       c+=haze*tint*(.009+.157*pow(saturate(.36*wet+.34*corr.w+.47*corr.x),5.))*glint;
       c*=.44+.47*wet;
    }else if(k==53||k==54){
       float2 strip=uv*float2(.051,.0315);
       float placed=step(.63,rand1(floor(strip)+.422));
       float x=abs(fract(strip.x)-.74);
       float unit=smoothstep(.16,.21,fract(strip.y))*(1.-smoothstep(.73,.82,fract(strip.y)));
       c+=hue*placed*unit*(2.51*exp(-sqr(x/.0085))+.063*exp(-sqr(x/.093)));
       c+=haze*float3(.016,.041,.065)*pow(saturate(R.y),6.);
    }
    return c*ao*(1.+haze*.66);
}

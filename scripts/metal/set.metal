// Wet close walls, galvanised cable and the sodium-free industrial district.
// The in-scene arrays use true luminance relative to the exposed barriers.
float3 setLight(Surface i,float3 n,float3 v,float3 b,int k,constant D& g,texture2d<float> noise){
    float3 p=i.p;
    float side=sign(p.x-axis(p.z));
    float3 silver=float3(.67,.864,1.);
    if(k==36)return b*i.mat.z;
    if(k==37)return float3(.625,.875,1.)*i.mat.z;
    if(k==33){
        float2 q=float2(i.uv.x+i.uv.y,i.uv.x-i.uv.y);
        float2 r=abs(fract(q)-.5);
        if(min(r.x,r.y)>.036)discard_fragment();
    }
    // Mottled windows recessed behind the horizontal slab edges.
    if(k==38){
        float2 q=float2(p.z*.507+p.x*.448,p.y*.256);
        float2 e=abs(fract(q)-.5);
        float2 ij=floor(q);
        float2 seed=dice(ij);
        float floorMask=step(.372,rand1(float2(ij.y,floor(p.x*.021))));
        float pane=(1.-smoothstep(.293,.339,e.x))*(1.-smoothstep(.14,.192,e.y));
        float3 tint=mix(float3(.42,.78,1.),float3(1.,.83,.61),step(.53,seed.y));
        float light=step(.82,seed.x)*floorMask*(.018+.39*seed.y*seed.y);
        return silver*(.0018+.002*seed.x)+tint*light*pane;
    }
    float2 plane=float2(p.z+.351*p.x,p.y+.15*p.x);
    float3 grit=noise.sample(surfaceMap,plane*float2(.090,.162)).xyz;
    float patch=cellNoise(plane*float2(.8,.68));
    float wet=cellNoise(plane*float2(9.7,.79));
    float damp=.44*patch+.32*wet+.24*grit.x;
    float3 V=normalize(v),R=reflect(-V,n);
    float edge=pow(1.-saturate(dot(n,V)),4.);
    float fres=.044+.73*edge;
    float3 sky=float3(.021,.036,.052)*(.42+saturate(n.y+.25));
    float3 c=b*sky*(.45+damp)+silver*fres*(.005+.023*saturate(R.y+.17));
    float shine=k==32||k==33?1.:.07;
    if(k==31){
        // Rain wash and salt marks on the lower face of the safety barrier.
        float streak=cellNoise(plane*float2(31.,1.83));
        float y=p.y;
        c*=.52+.63*damp+.24*streak;
        c+=silver*(.003+.006*patch)*smoothstep(.14,.78,y);
        c*=.37+.63*smoothstep(.05,.27,y);
        shine=.09+.15*streak;
    }
    if(k==34||k==35){
        float x=p.z+.23*p.x;
        float rib=abs(fract(x*5.66)-.5);
        float band=.43+.57*smoothstep(.031,.11,rib);
        c*=band;
        shine*=band;
        if(k==34){
            float2 panels=plane*float2(.83,.45);
            float2 ij=floor(panels);
            float2 s=abs(fract(panels)-.5);
            float2 a=dice(ij);
            float inside=(1.-smoothstep(.32,.36,s.x))*(1.-smoothstep(.13,.16,s.y));
            c+=float3(.12,.15,.16)*inside*step(.978,a.y)*a.x*smoothstep(3.,5.,p.y);
        }
    }
    // Hardened glances on the upper lip, plus soft spill down the fence.
    float z=p.z;
    for(int j=0;j<2;j++){
        float sg=j==0?-1.:1.;
        float spacing=j==0?24.:48.;
        float start=j==0?224.:212.;
        float h=j==0?11.:10.5;
        float weight=j==0?1.:.34;
        float dz=start+spacing*floor((z-start)/spacing+.5);
        float slope=bend(dz);
        float x=sg*7.75*rsqrt(1.+slope*slope);
        float3 l=float3(axis(dz)+x,h,dz-slope*x)-p;
        float d2=dot(l,l);
        float smoothLight=weight*47./(d2+22.);
        l*=rsqrt(max(.0001,d2));
        float nl=saturate(dot(n,l));
        float facing=saturate(dot(R,l));
        float glaze=pow(facing,44.)*1.8+pow(facing,309.)*5.1;
        float blur=pow(facing,8.)*.47;
        c+=silver*smoothLight*(b*(.058+.44*nl)*(.48+.89*damp)+(glaze+blur)*shine*(.18+fres)*(.43+grit.y));
        if(k==32||k==33)c+=silver*weight*.018*(nl+.15)*pow(11./sqrt(d2+48.),3.);
    }
    c+=float3(.003,.008,.021)*exp(-sqr(3.4*(p.y-(side<0.?2.67:1.03))))*(.44+patch);
    return c;
}

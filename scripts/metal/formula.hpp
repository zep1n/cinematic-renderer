#pragma once
#include "geo.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <initializer_list>
#include <vector>

namespace zep_formula {
inline float mix1(float a,float b,float t){return a+(b-a)*t;}
inline float sq(float x){return x*x;}
inline P between(P a,P b,float t){return a+(b-a)*t;}

// A regular patch with shared vertices, tangent-space normals and optional periodic U.
template<class F>
inline void skin(Geo& g,Mat m,int nu,int nv,float sign,F fn,bool loop=false){
    const int w=nu+1;
    std::vector<P> p(w*(nv+1));
    for(int j=0;j<=nv;j++) for(int i=0;i<=nu;i++) p[j*w+i]=fn(float(i)/nu,float(j)/nv);
    unsigned base=(unsigned)g.v.size();
    for(int j=0;j<=nv;j++) for(int i=0;i<=nu;i++){
        int k=j*w+i;
        P du=p[i<nu?k+1:loop?j*w+1:k]-p[i>0?k-1:loop?j*w+nu-1:k];
        P dv=p[j<nv?k+w:k]-p[j>0?k-w:k];
        P n=cp(du,dv)*sign;
        if(std::abs(n.x)+std::abs(n.y)+std::abs(n.z)<1.e-12f) n=P{0,1,0};
        g.put(p[k],norm(n),m,U{float(i)/nu,float(j)/nv});
        if(i>0&&j>0){
            int a=int(base)+k-w-1,c=a+w+1;
            if(sign>0){g.tri(a,a+1,c); g.tri(a,c,a+w);}
            else {g.tri(a,c,a+1); g.tri(a,a+w,c);}
        }
    }
}
template<class F>
inline void tube(Geo& g,Mat m,float r,int n,F fn,int sides=8){
    // Carry one orthonormal frame along the centreline. A single strip avoids
    // flat caps interrupting the specular reflections in a curved tube.
    P a={};
    for(int i=0;i<=n;i++){
        P o=fn(float(i)/n);
        P d=norm(fn(float(std::min(n,i+1))/n)-fn(float(std::max(0,i-1))/n));
        if(!i) a=std::abs(d.y)>.86f?P{1,0,0}:P{0,1,0};
        P b=norm(cp(d,a)); a=cp(b,d);
        unsigned start=g.v.size();
        for(int j=0;j<sides;j++){
            float t=j*2*pi/sides;
            P N=a*cos(t)+b*sin(t);
            g.put(o+N*r,N,m);
            if(i){
                unsigned h=start+j,k=start+(j+1)%sides;
                g.tri(h-sides,k-sides,k);
                g.tri(h-sides,k,h);
            }
        }
    }
}

// Uniform Catmull-Rom interpolation along each set of transverse stations.
template<int N> struct Sections {
    using Row=std::array<float,N>;
    std::vector<Row> data;
    Sections(std::initializer_list<Row> list):data(list){}
    Row operator()(float v)const{
        const int last=(int)data.size()-1;
        float t=std::clamp(v,0.f,1.f)*last;
        int k=std::min(int(t),last-1);
        t-=k;
        const Row &a=data[std::max(0,k-1)], &b=data[k], &c=data[k+1], &d=data[std::min(last,k+2)];
        Row out;
        for(int i=0;i<N;i++) out[i]=b[i]+.5f*t*((c[i]-a[i])+t*((2*a[i]-5*b[i]+4*c[i]-d[i])+t*(3*(b[i]-c[i])+d[i]-a[i])));
        return out;
    }
};

struct Car {
    Geo& b;
    const Mat orange{0xff6907,.215f,.49f,0,1}, amber{0xff8a0a,.23f,.38f,0,1},
      carbon{0x17191e,.285f,.34f,0,2}, dark{0x0a0c10,.23f,.42f,0,2},
      gloss{0x101216,.155f,.52f}, white{0xf6f4ea,.23f,.22f,0,1},
      alloy{0x687078,.225f,.90f}, gun{0x303239,.25f,.82f}, black{0x030306,.82f,0,0,9},
      red{0xfc0610,.18f,.28f,9}, lens{0x830208,.15f,.30f,.26f},
      ice{0x61dcff,.105f,.26f,2.55f,17}, blue{0x289fff,.12f,.34f,1.65f,17},
      glass{0x102339,.09f,.83f}, visor{0x15416a,.07f,.93f,0.f,18};

    void wheel(Geo& g,float s,bool front){
        P o{(front?.835f:.8f)*s,.36f,front?1.76f:-1.7f};
        float hw=front?.155f:.195f;
        Mat tire{0x16181b,.42f,.08f,0,3}, wall{0x141519,.46f,.04f,0,3};
        struct Profile {float x,y;}; auto band=[&](Mat m,std::initializer_list<Profile> points,int n=96){
            const auto* p=points.begin();
            int count=int(points.size())-1;
            skin(g,m,n,count,s,[&](float u,float v){
                auto q=p[int(v*count+.5f)];
                return o+P{q.x*hw*s,q.y*std::cos(2*pi*u),q.y*std::sin(2*pi*u)};
            },true);
        };
        band(wall,{{-.92f,.231f},{-.963f,.245f},{-.994f,.27f},{-1,.3f},{-.987f,.329f},{-.965f,.34f}});
        band(tire,{{-.965f,.34f},{-.93f,.349f},{-.863f,.355f},{-.77f,.358f},{-.53f,.3595f},
                   {0,.36f},{.53f,.3595f},{.77f,.358f},{.863f,.355f},{.93f,.349f},{.965f,.34f}});
        band(wall,{{.965f,.34f},{.987f,.329f},{1,.306f},{1,.300f}});
        band(orange,{{1,.300f},{1.003f,.293f},{1,.282f}});
        band(wall,{{1,.282f},{.985f,.262f},{.962f,.244f},{.926f,.232f}});
        band(gun,{{-.944f,.228f},{-.944f,.235f},{.945f,.235f},{.956f,.229f},{.946f,.223f},{.845f,.218f}},64);
        band(gloss,{{.845f,.218f},{.812f,.203f},{.842f,.16f},{.854f,.075f},{.817f,.046f}},64);
        band(gun,{{-.955f,.044f},{-.905f,.156f},{-.875f,.204f},{-.944f,.228f}},40);
        band(alloy,{{.94f,.237f},{.959f,.235f},{.962f,.232f}});
        band(dark,{{.81f,.054f},{.854f,.051f},{.883f,.042f},{.883f,.029f}},32);
        // Flush carbon aero cover with a satin bevel on each swept air outlet.
        band(gun,{{.865f,.078f},{.896f,.069f},{.899f,.057f},{.84f,.051f}},40);
        band(orange,{{.91f,.070f},{.91f,.065f}},40);
        auto pos=[&](float angle,float r,float depth){
            return o+P{depth*hw*s,r*std::cos(angle),r*std::sin(angle)};
        };
        for(int i=0;i<10;i++){
            float a=i*(pi/5);
            g.quad(pos(a,.081f,.86f),pos(a+.11f,.081f,.89f),pos(a+.4f,.206f,.91f),pos(a+.35f,.206f,.846f),gun);
            g.quad(pos(a+.11f,.081f,.89f),pos(a+.16f,.081f,.87f),pos(a+.44f,.206f,.86f),pos(a+.4f,.206f,.91f),carbon);
            g.quad(pos(a+.15f,.153f,.85f),pos(a+.29f,.153f,.89f),pos(a+.39f,.201f,.903f),pos(a+.145f,.201f,.85f),black);
            g.quad(pos(a+.397f,.19f,.915f),pos(a+.415f,.19f,.911f),pos(a+.45f,.205f,.905f),pos(a+.427f,.205f,.91f),alloy);
        }
        for(float a:{0.f,pi})for(int k=0;k<5;k++){
            float t=a+.047f*k;
            g.quad(pos(t,.311f,1.004f),pos(t+.047f,.311f,1.004f),pos(t+.047f,.318f,1.f),pos(t,.318f,1.f),white);
        }
        auto axis=[&](float x){return o+P{s*hw*x,0,0};};
        g.rod(axis(-1.04f),axis(.884f),.045f,gun,16);
        g.rod(axis(.884f),axis(.946f),.033f,alloy,6);
        g.rod(axis(.946f),axis(.954f),.023f,dark,12);
        g.rod(axis(.954f),axis(.962f),.014f,orange,8);
    }

    void rear(){
        // Curved pressure surface of the rear flap and a matching UV patch.
        auto flap=[](float x,float t){
            float q=x/.66f, e=q*q;
            return P{x,.781f+.216f*t+e*(.103f-.036f*t)-.032f*e*e*e*e,
                     -2.302f-.136f*t+.031f*e-.038f*t*(1-t)};
        };
        auto frontFlap=[&](float x,float t){
            return flap(x,t)+P{0,.006f,.011f+.034f*(1-t)+.074f*t*(1-t)};
        };
        skin(b,orange,40,9,1,[&](float u,float v){return flap((u*2-1)*(.647f-.092f*v),1-v);});
        skin(b,orange,40,6,1,[&](float u,float v){return frontFlap((u*2-1)*(.555f+.092f*v),v);});
        for(int side:{0,1}){
            skin(b,side?amber:orange,40,1,side?-1:1,[&](float u,float v){
                float x=(u*2-1)*(.555f+.092f*side);
                return between(flap(x,side),frontFlap(x,side),v);
            });
        }
        skin(b,Mat{0xffffff,.25f,.15f,0,8},32,8,1,[&](float u,float v){
            return flap(.92f*(u-.5f),.5f+(.5f-v)*(.92f/4.7f/.216f))+P{0,0,-.0024f};
        });
        auto plane=[](float x,float v){
            x*=.93f-v*.091f;
            float q=sq(x/.565f);
            return P{x,.763f-.094f*v-.046f*v*(1-v)+.09f*q*q,-2.306f+.313f*v+.035f*q};
        };
        skin(b,carbon,32,7,-1,[&](float u,float v){return plane((u-.5f)*1.226f,v);});
        skin(b,dark,32,7,1,[&](float u,float v){return plane((u-.5f)*1.226f,v)-P{0,.014f,0};});
        for(int k:{0,1})skin(b,gloss,32,1,k?-1:1,[&](float u,float v){
            return plane((u-.5f)*1.226f,k)-P{0,.014f*v,0};
        });
        for(float s:{-1.f,1.f}){
            // Swept, tapered end fences. Their rear edges turn in towards the gearbox.
            auto fence=[&](float u,float v,float w){
                float x=.431f+.17f*v*v+(.078f+.006f*v)*u-w*(.056f-.037f*u+.009f*w);
                float y=.244f+.795f*v+w*(.155f-.216f*v);
                float z=-2.205f-.242f*v+.013f*u*u+.018f*(1-v)+w*(.164f+.312f*v);
                return P{s*x,y,z};
            };
            for(int k:{0,1}){
                skin(b,k?carbon:dark,8,24,k?s:-s,[&](float u,float v){return fence(u,v,k);});
                skin(b,carbon,12,24,k?-s:s,[&](float u,float v){return fence(k,v,u);});
                skin(b,gloss,8,9,k?-s:s,[&](float u,float v){return fence(u,k,v);});
            }
            // The white sweep wraps continuously around the rear chamfer.
            skin(b,white,28,5,-s,[&](float u,float v){
                float f=.017f+.983f*u;
                return fence(f*f,.425f+(.295f+.129f*v)*f,0)+P{.0016f*s,0,-.0019f};
            });
            skin(b,white,10,4,-s,[&](float u,float v){
                return fence(1,.72f+.148f*u+(.129f-.068f*u)*v,u)+P{s*.0016f,0,-.0019f};
            });
            // Under-wing horizontal rain strips with dark optical housings.
            P lamp{s*.428f,.748f,-2.319f};
            b.block(lamp,{.133f,.025f,.036f},dark);
            b.block(lamp-P{0,0,.019f},{.122f,.014f,.006f},lens);
            b.block(lamp-P{0,0,.023f},{.115f,.0065f,.003f},red);
            P root{s*.069f,.365f,-1.953f},tip{s*.068f,.712f,-2.156f};
            b.prism((root+tip)*.5f,{.010f,0,0},(tip-root)*.5f,{0,0,.067f},carbon);
            b.rod(root-P{0,0,.06f},tip-P{0,0,.06f},.0105f,gloss,8);
            b.rod({s*.303f,.254f,-2.036f},{s*.43f,.711f,-2.21f},.0125f,carbon,8);
            b.rod({s*.085f,.46f,-2.087f},{s*.085f,.679f,-2.177f},.009f,gun,8);
            b.rod({s*.029f,.441f,-2.082f},{s*.106f,.441f,-2.082f},.029f,carbon,12);
            b.rod({s*.103f,.441f,-2.082f},{s*.109f,.441f,-2.082f},.014f,alloy,6);
            b.block({s*.484f,.791f,-2.214f},{.014f,.082f,.141f},carbon);
            b.block({s*.442f,.73f,-2.245f},{.021f,.043f,.138f},carbon);
        }
        b.block({0,.787f,-2.213f},{.032f,.121f,.178f},carbon);
        b.rod({0,.827f,-2.271f},{0,.696f,-1.988f},.013f,gun,12);
        // Titanium exhaust nozzle with a dark inner wall.
        auto exhaust=[&](Mat m,float r1,float r2,float z1,float z2,float sign){
            skin(b,m,32,1,sign,[&](float u,float v){
                float r=mix1(r1,r2,v);
                return P{std::cos(u*2*pi)*r,.432f+std::sin(u*2*pi)*r,mix1(z1,z2,v)};
            },true);
        };
        exhaust(gun,.056f,.064f,-2.302f,-1.828f,1);
        exhaust(Mat{0x8a6744,.244f,.84f},.058f,.061f,-2.259f,-2.192f,1);
        exhaust(alloy,.061f,.061f,-2.209f,-2.199f,1);
        exhaust(gun,.059f,.069f,-2.173f,-2.113f,1);
        b.oval({0,.349f,-1.996f},{.14f,.147f,.182f},dark,24,12);
        exhaust(alloy,.057f,.056f,-2.312f,-2.299f,1);
        exhaust(black,.050f,.057f,-2.312f,-2.046f,-1);
        exhaust(alloy,.050f,.057f,-2.312f,-2.312f,1);
        b.rod({0,.432f,-2.219f},{0,.432f,-2.209f},.054f,black,32);
        b.oval({0,.386f,-2.073f},{.105f,.106f,.12f},gun,24,12);
        #include "finishing.inc"
        b.block({0,.28f,-2.276f},{.137f,.191f,.155f},carbon);
        b.block({0,.276f,-2.357f},{.121f,.165f,.013f},gun);
        b.block({0,.276f,-2.366f},{.109f,.153f,.009f},lens);
        for(float x:{-.054f,.054f})for(float y:{-.076f,.076f}){
            P p{x,.276f+y,-2.365f};
            b.rod(p,p-P{0,0,.006f},.004f,alloy,6);
        }
        for(int i=-2;i<=2;i++)for(int j=-3;j<=3;j++){
            P p{i*.0196f,.276f+j*.0196f,-2.372f};
            b.rod(p,p-P{0,0,.004f},.0059f,red,12);
        }
    }

    void floor(){
        // The floor narrows between the rear tyres and opens into two diffuser tunnels.
        Sections<3> sections{{-2.316f,.551f,.324f},{-2.15f,.562f,.296f},{-1.92f,.554f,.206f},
            {-1.62f,.548f,.118f},{-1.42f,.556f,.092f},{-1.31f,.608f,.081f},
            {-1.226f,.793f,.079f},{-1.077f,.844f,.086f},{-.54f,.852f,.081f},
            {.36f,.836f,.082f},{.89f,.824f,.105f},{1.09f,.796f,.152f},{1.215f,.727f,.183f}};
        auto deck=[&](float x,float v){
            auto a=sections(v);
            float edge=std::pow(std::abs(x),4.f);
            return P{x*a[1],a[2]-.4f*(a[2]-.08f)*edge,a[0]+.069f*edge*(1-v)};
        };
        skin(b,carbon,24,48,-1,[&](float u,float v){return deck(2*u-1,v);});
        skin(b,dark,24,48,1,[&](float u,float v){return deck(2*u-1,v)-P{0,.026f,0};});
        for(int k:{0,1})skin(b,carbon,24,1,k?-1:1,[&](float u,float v){
            return deck(2*u-1,k)-P{0,.026f*v,0};
        });
        for(float s:{-1.f,1.f}){
            skin(b,carbon,2,48,-s,[&](float u,float v){return deck(s,v)-P{0,.026f*u,0};});
            for(float x:{.245f,.512f,.755f,.981f}){
                auto fin=[&](float u,float v){
                    P p=deck(s*(x-.044f*v+.052f*(1-u)*x),v*.328f);
                    p.y=mix1(.048f,p.y-.012f,u);
                    p.z+=.043f*(1-u);
                    return p;
                };
                skin(b,carbon,2,13,s,fin);
                tube(b,gun,.0035f,2,[&](float u){return fin(u,0);},5);
                skin(b,dark,2,13,-1,[&](float u,float v){
                    return fin(0,v)+P{.014f*s*(u-.5f),0,0};
                });
            }
            skin(b,carbon,6,17,-s,[&](float u,float v){
                P p=deck(s,.32f*v);
                return p+P{.017f*s*std::sin(u*pi*.5f),-.030f*(1.f-std::cos(u*pi*.5f)),0};
            });
            for(int k=0;k<3;k++){
                skin(b,carbon,2,8,s,[&](float u,float v){
                    P p=deck(s*(.56f+.189f*k+.067f*v),.789f+.21f*v);
                    p.y=mix1(.047f,p.y+.117f*v,u);
                    p.z+=.055f*v*u;
                    return p;
                });
            }
            skin(b,gloss,3,19,s,[&](float u,float v){
                P p=deck(s,.551f+.385f*v);
                p.y+=u*(.021f+.11f*v*v*v);
                p.x+=s*(.011f+.016f*std::sin(v*pi))*u;
                return p;
            });
            tube(b,amber,.0037f,16,[&](float u){return deck(s,.532f+.349f*u);},5);
        }
        b.block({0,.076f,-.18f},{.291f,.066f,2.94f},dark);
        b.block({0,.184f,-2.038f},{.145f,.251f,.498f},dark);
    }

    void suspension(float s,bool front){
        const float z=front?1.76f:-1.70f, x=front?.642f:.584f;
        P center{s*x,.36f,z};
        b.rod(center,center+P{s*.119f,0,0},.111f,gun,16);
        b.rod(center-P{s*.025f,0,0},center,.145f,carbon,24);
        b.rod(center-P{0,.106f,0},center+P{0,.113f,0},.026f,gun,10);
        auto arm=[&](P a,P c,float rad){
            P mid=between(a,c,.90f);
            b.rod(a,mid,rad,carbon,8,rad*.75f);
            b.rod(mid,c,rad*.84f,alloy,8);
            b.rod(a,between(a,c,.073f),rad*1.13f,gun,8);
        };
        for(int upper:{0,1}){
            float h=upper?.454f:.254f;
            P knuckle{s*x,h,z};
            P abaft{s*.052f,h+(upper?-.028f:.014f),z-(front?.366f:.274f)};
            P ahead{s*.052f,h+(front&&upper?-.043f:.016f),z+(front?.283f:.422f)};
            arm(abaft,knuckle,.016f);
            arm(ahead,knuckle,.016f);
            b.oval(abaft,{.041f,.033f,.048f},gun,10,6);
            b.oval(ahead,{.041f,.033f,.048f},gun,10,6);
        }
        arm(P{.053f*s,.47f,z+.026f},P{s*x,.235f,z},.012f);
        arm(P{.067f*s,.312f,z-.202f},P{s*x,.354f,z-.087f},.011f);
        if(!front){
            b.rod({0,.356f,z},center,.023f,gun,12);
            b.rod({s*.157f,.356f,z},{s*.197f,.356f,z},.035f,gloss,12);
        }else{
            auto guard=[&](float u,float v){
                float a=-1.16f+v*1.54f;
                return P{s*(.657f+.096f*u),.36f+.389f*std::cos(a),z+.389f*std::sin(a)};
            };
            skin(b,carbon,4,14,-s,guard);
            skin(b,dark,2,14,s,[&](float u,float v){
                return between(guard(0,v),center-P{s*.027f,0,0},u*.35f);
            });
            b.rod(center,guard(0,.19f),.015f,carbon,8);
        }
    }

    void chassis(){
        // z, waist, lower datum, upper datum.
        Sections<4> cell{{-2.135f,.084f,.279f,.455f},{-1.947f,.133f,.217f,.489f},
          {-1.686f,.17f,.168f,.533f},{-1.391f,.196f,.119f,.552f},{-.915f,.242f,.085f,.567f},
          {-.545f,.306f,.077f,.602f},{-.129f,.321f,.072f,.594f},{.379f,.304f,.082f,.637f},
          {.814f,.258f,.127f,.616f},{1.241f,.208f,.213f,.575f},{1.697f,.159f,.248f,.534f},
          {2.048f,.137f,.236f,.466f},{2.39f,.121f,.178f,.339f},{2.708f,.111f,.119f,.251f},
          {2.867f,.093f,.106f,.221f},{2.919f,.053f,.117f,.19f},{2.937f,.008f,.142f,.171f}};
        auto fuselage=[&](float u,float v){
            auto a=cell(v);
            float c=std::cos(u),s=std::sin(u);
            return P{s*(1+.315f*c*c)*a[1],mix1(a[2],a[3],.5f+.5f*c*(1+.28f*s*s)),a[0]};
        };
        skin(b,dark,18,13,-1,[&](float u,float v){return fuselage((u-.5f)*3.45f,v*(13.f/53.f));});
        skin(b,orange,18,40,-1,[&](float u,float v){return fuselage((u-.5f)*3.45f,(13.f+40*v)/53.f);});
        skin(b,carbon,14,53,-1,[&](float u,float v){return fuselage(1.725f+u*(2*pi-3.45f),v);});
        b.oval({0,.156f,2.933f},{.019f,.019f,.008f},orange,12,6);
        for(float s:{-1.f,1.f}){
            skin(b,gloss,4,24,-s,[&](float u,float v){
                P p=fuselage(s*(.71f+.306f*u)*(.5f+.5f*v),.451f+.467f*v);
                return p+P{.0016f*s,.0019f,0};
            });
            skin(b,white,2,24,-s,[&](float u,float v){
                P p=fuselage(s*(1.02f+.059f*u)*(.5f+.5f*v),.451f+.467f*v);
                return p+P{.0016f*s,.0019f,0};
            });
            // Recessed optical ports in the nose-mounted camera fairings.
            b.oval({s*.153f,.344f,2.194f},{.082f,.023f,.054f},carbon,16,7);
            P eye{s*.201f,.344f,2.226f};
            b.rod(eye,eye+P{0,0,.014f},.015f,gun,12,.012f);
            b.rod(eye+P{0,0,.014f},eye+P{0,0,.015f},.009f,glass,12);
            // Tapered negative-space chevron over the upper nose.
            skin(b,white,4,8,-s,[&](float u,float v){
                float a=.575f*v;
                return fuselage(a*s,.748f-.02f*v+.009f*u*(1.f-.88f*v))+P{.001f*s,.002f,.001f};
            });
        }
        // Tapered engine cowling and the airbox fairing.
        Sections<4> cowling{{-1.934f,.048f,.395f,.516f},{-1.652f,.117f,.362f,.612f},
            {-1.36f,.158f,.316f,.699f},{-1.096f,.18f,.29f,.817f},{-.809f,.211f,.255f,.933f},
            {-.588f,.225f,.256f,.961f},{-.439f,.207f,.305f,.962f},{-.374f,.181f,.363f,.927f}};
        auto spine=[&](float u,float v){
            auto a=cowling(v);
            float c=std::cos(u);
            return P{std::sin(u)*a[1]*(1-.399f*c),mix1(a[2],a[3],.5f+.5f*c),a[0]};
        };
        skin(b,carbon,22,11,-1,[&](float u,float v){return spine(u*2*pi,v*(11.f/27.f));},true);
        skin(b,orange,22,16,-1,[&](float u,float v){return spine(u*2*pi,(11.f+16.f*v)/27.f);},true);
        for(float s:{-1.f,1.f}){
            skin(b,dark,4,22,-s,[&](float u,float v){
                return spine(s*(.32f+.411f*u+.446f*v),v)+P{s*.002f,.0018f,0};
            });
            skin(b,carbon,2,16,s,[&](float u,float v){
                P p=spine(0,v*.78f+.056f);
                return p+P{.006f*s,(-.024f+.099f*u)*(1.f-v),0};
            });
        }
        b.oval({0,.689f,-.398f},{.195f,.249f,.06f},orange,22,11);
        b.oval({0,.835f,-.331f},{.129f,.112f,.071f},carbon,22,10);
        b.oval({0,.839f,-.307f},{.108f,.095f,.056f},black,20,9);
        b.rod({0,.942f,-.467f},{0,1.006f,-.467f},.024f,carbon,10);
        b.block({0,1.021f,-.467f},{.221f,.04f,.057f},gloss);
        b.block({0,1.043f,-.467f},{.214f,.005f,.049f},amber);
        for(float s:{-1.f,1.f}){
            P p={.073f*s,1.021f,-.467f+.027f*s};
            b.rod(p,p+P{0,0,.005f*s},.0155f,gun,12);
            b.rod(p+P{0,0,.005f*s},p+P{0,0,.006f*s},.011f,glass,12);
        }
    }

    void pod(float s){
        // A broad upper shoulder and a recessed lower return feed the floor.
        Sections<5> ribs{{-1.584f,.196f,.053f,.249f,.395f},{-1.315f,.243f,.132f,.171f,.421f},
            {-.926f,.349f,.241f,.137f,.49f},{-.531f,.422f,.308f,.136f,.562f},
            {-.109f,.474f,.325f,.148f,.602f},{.223f,.501f,.307f,.196f,.611f},
            {.454f,.497f,.291f,.261f,.615f},{.595f,.497f,.273f,.32f,.594f},
            {.678f,.498f,.246f,.354f,.57f}};
        auto point=[&](float a,float v){
            auto r=ribs(v);
            float c=std::cos(a),d=std::sin(a);
            return P{s*(r[1]+d*r[2]*(1+.3f*c*c)*(.879f+.18f*c)),mix1(r[3],r[4],.5f+.5f*c*(1+.32f*d*d)),r[0]-.101f*c*v*v};
        };
        auto edge=[](float v){return 1.49f-.495f*std::sin(v*pi)-.051f*v;};
        auto lower=[](float v){return 1.881f-.066f*std::sin(v*pi);};
        auto stripe=[&](Mat m,int n,auto a,auto c){
            skin(b,dark,n,9,-s,[&](float u,float f){
                float v=f*(9.f/32.f);
                return point(mix1(a(v),c(v),u),v);
            });
            skin(b,m,n,23,-s,[&](float u,float f){
                float v=(9+23*f)/32.f;
                return point(mix1(a(v),c(v),u),v);
            });
        };
        stripe(orange,12,[](float){return -1.35f;},edge);
        stripe(white,2,edge,[&](float v){return edge(v)+.073f;});
        stripe(dark,8,[&](float v){return edge(v)+.073f;},lower);
        stripe(orange,3,lower,[&](float v){return lower(v)+.146f;});
        stripe(carbon,9,[&](float v){return lower(v)+.146f;},[](float){return 2*pi-1.35f;});
        P c{s*.498f,.462f,.678f};
        auto rim=[&](float u,float v){
            return between(point(u*2*pi,1),c,v)+P{0,0,.023f*std::sin(pi*v*4)};
        };
        skin(b,orange,36,4,-s,[&](float u,float v){return rim(u,v*.165f);},true);
        skin(b,carbon,36,3,-s,[&](float u,float v){return rim(u,.165f+.123f*v);},true);
        skin(b,black,36,2,-s,[&](float u,float v){return between(rim(u,.288f),c-P{0,0,.094f},v);},true);
        // The intake eyebrow follows the rolled lip and fades into the outboard cheek.
        skin(b,ice,20,2,-s,[&](float u,float v){
            float t=(-.93f+2.38f*u)/(2*pi);
            return rim(t,.223f+.099f*(v-.5f)*(.22f+.78f*sin(pi*u)))+P{0,.002f,.0035f};
        });
        skin(b,blue,1,18,-s,[&](float u,float v){
            float t=.487f+v*.424f;
            float a=edge(t)+.233f+.196f*(1-v)+u*(.014f+.049f*v);
            return point(a,t)+P{.003f*s,.002f,0};
        });
        // Swept louvres over a black plenum. Each lip rises towards the rear.
        auto vent=[&](float u,float v,float lift){
            float a=mix1(-.56f,.44f,u)*(.71f+.29f*v);
            return point(a,.365f+.274f*v+.049f*u*u)+P{.002f*s*sin(a),lift,0};
        };
        skin(b,black,10,12,-s,[&](float u,float v){return vent(u,v,.0037f);});
        for(int k=0;k<7;k++){
            auto slat=[&](float u,float v){
                float h=.0045f+.017f*(1-v)*sin(u*pi);
                return vent(u,(k+.21f+.79f*v)/7,h);
            };
            skin(b,carbon,8,2,-s,slat);
            skin(b,gun,8,1,s,[&](float u,float v){
                return slat(u,0)-P{0,.003f*v,0};
            });
        }
    }

    void pilot(){
        b.oval({0,.58f,-.022f},{.274f,.079f,.473f},carbon,28,12);
        b.oval({0,.608f,-.029f},{.226f,.054f,.384f},black,28,12);
        b.oval({0,.663f,-.191f},{.211f,.073f,.142f},dark,20,9);
        // The race helmet flares at the cheekbones and has a forward chin bar.
        Sections<4> shell{{.649f,.069f,.079f,-.108f},{.679f,.114f,.148f,-.101f},
            {.717f,.131f,.16f,-.111f},{.757f,.136f,.155f,-.123f},
            {.814f,.128f,.144f,-.128f},{.863f,.101f,.112f,-.133f},
            {.893f,.058f,.064f,-.132f},{.903f,.001f,.001f,-.131f}};
        auto helmet=[&](float a,float t,float dr){
            auto p=shell(t);
            return P{(p[1]+dr)*sin(a),p[0],p[3]+(p[2]+dr)*cos(a)};
        };
        skin(b,gloss,32,21,1,[&](float u,float v){return helmet(2*pi*u,v,0);},true);
        auto shield=[](float u,float v){
            float a=(u-.5f)*3.23f,c=cos(a),r=1-.027f*v+.094f*v*(1-v);
            return P{.142f*r*sin(a),.741f+.066f*v-.019f*c*(1-v),-.119f+.17f*r*c-.009f*v};
        };
        skin(b,visor,30,6,1,shield);
        for(int i:{0,1})tube(b,i?orange:dark,i?.0055f:.004f,24,[&](float u){return shield(u,i);},6);
        // Compact steering yoke, recessed instrument glass and shift lights.
        b.block({0,.674f,.168f},{.225f,.098f,.035f},carbon);
        b.block({0,.684f,.148f},{.114f,.061f,.007f},glass);
        for(int k=-4;k<=4;k++)
            b.block({k*.011f,.718f,.147f},{.007f,.0038f,.0036f},k<2?blue:gun);
        for(float s:{-1.f,1.f}){
            skin(b,orange,9,12,s,[&](float u,float v){
                float a=.245f+.87f*u+.65f*(1-v);
                return helmet(s*a,.556f+.409f*v,.0026f);
            });
            skin(b,white,2,12,s,[&](float u,float v){
                return helmet(s*(.121f+.082f*u+.65f*(1-v)),.556f+.409f*v,.0026f);
            });
            skin(b,orange,11,3,s,[&](float u,float v){
                return helmet(s*(1.79f*u),.153f+.08f*v+.099f*u,.0028f);
            });
            P pin{s*.138f,.772f,-.121f};
            b.rod(pin,pin+P{s*.008f,0,0},.022f,dark,12);
            b.rod(pin+P{s*.008f,0,0},pin+P{s*.01f,0,0},.013f,alloy,10);
            // Gloves wrap the outer grips. The thumbs curve in towards the controls.
            P grip={s*.119f,.679f,.17f};
            b.rod(grip-P{0,.059f,0},grip+P{0,.052f,0},.019f,dark,10);
            b.rod({s*.176f,.594f,-.083f},{s*.144f,.648f,.097f},.048f,dark,12,.033f);
            b.rod({s*.149f,.639f,.07f},{s*.14f,.651f,.109f},.036f,orange,12,.033f);
            b.oval({s*.132f,.67f,.143f},{.036f,.044f,.057f},carbon,14,8);
            for(int i=0;i<4;i++){
                b.oval({s*(.124f+.003f*i),.699f-.016f*i,.182f-.002f*i},
                       {.029f,.0097f,.021f},i==0?white:dark,10,5);
            }
            b.rod({s*.136f,.674f,.117f},{s*.089f,.695f,.14f},.014f,orange,10,.012f);
            b.oval({s*.088f,.695f,.141f},{.013f,.012f,.013f},carbon,10,6);
            b.rod({s*.079f,.677f,.144f},{s*.079f,.677f,.151f},.011f,amber,10);
            auto hoop=[&](float t){
                float a=pi*.5f*t;
                return P{s*.268f*std::sin(a),.852f-.044f*t*t,.357f-.539f*(1-std::cos(a))};
            };
            tube(b,gloss,.023f,16,hoop,10);
            b.rod(hoop(1),{s*.224f,.613f,-.324f},.024f,carbon,10,.044f);
            b.oval({s*.223f,.605f,-.322f},{.06f,.052f,.107f},carbon,16,8);
            b.rod({s*.243f,.606f,.278f},{s*.511f,.657f,.348f},.012f,carbon,8);
            b.rod({s*.531f,.594f,.32f},{s*.511f,.657f,.348f},.008f,gloss,8);
            b.oval({s*.523f,.686f,.342f},{.089f,.039f,.032f},orange,16,8);
            b.block({s*.523f,.686f,.318f},{.147f,.052f,.016f},carbon);
            b.block({s*.523f,.686f,.308f},{.131f,.04f,.005f},Mat{0x576675,.091f,.9f});
        }
        b.rod({0,.841f,.358f},{0,.626f,.407f},.019f,gloss,12,.03f);
    }

    void nose(){
        for(float s:{-1.f,1.f}){
            for(int k=0;k<4;k++){
                auto foil=[&](float u,float v){
                    float arch=.064f*std::sin(u*pi)*k/3;
                    float h=.084f+.049f*k+.015f*u*u+arch;
                    float z=3.002f-.124f*k-.218f*u*u;
                    float y=h+.044f*v-.027f*std::sin(pi*v);
                    z-=v*(.151f+.024f*(1-u));
                    // Match the local outward cant of the tip fence at each foil.
                    float tipT=(z-2.199f)/.614f;
                    float tipV=(y-.073f)/(.266f-.082f*tipT);
                    float span=.961f+.019f*tipV;
                    return P{s*span*u,y,z};
                };
                skin(b,k==2?orange:carbon,18,5,s,foil);
                skin(b,dark,18,4,-s,[&](float u,float v){return foil(u,v)-P{0,.011f,0};});
                for(int i:{0,1})skin(b,k==2?amber:gloss,18,1,i?-s:s,[&](float u,float v){
                    return foil(u,i)-P{0,.011f*v,0};
                });
                if(k==0){
                    // A painted leading edge extends into the foot of the endplate.
                    skin(b,orange,14,2,s,[&](float u,float v){
                        return foil(.41f+.59f*u,(.011f+.181f*u)*v)+P{0,.0024f,0};
                    });
                }
                if(k==3){
                    // Tapered optics are faired into the top flap, leaving the central
                    // slot clear. The dark surround and blade share a swept profile.
                    auto leading=[&](float t,float v,float depth){
                        float span=.235f+.596f*t;
                        float w=.0055f+.009f*sin(pi*t);
                        auto p=foil(span,0);
                        p.y+=w*v-.0045f+.003f*t;
                        p.z+=depth;
                        return p;
                    };
                    skin(b,gloss,19,3,s,[&](float u,float v){
                        return leading(u,v*2-1,.009f+.004f*sin(v*pi));
                    });
                    for(int i:{0,1})skin(b,carbon,19,1,i?s:-s,[&](float u,float v){
                        return between(leading(u,2*i-1,.009f),
                            foil(.235f+.596f*u,.32f)-P{0,i?-.002f:.012f,0},v);
                    });
                    skin(b,ice,17,2,s,[&](float u,float v){
                        return leading(.015f+.795f*u,(v-.5f)*.92f,.015f);
                    });
                    for(int i=0;i<3;i++)skin(b,blue,2,1,s,[&](float u,float v){
                        return leading(.82f+.056f*i+.042f*u+.015f*v,1.17f*(v-.5f),.015f);
                    });
                }
                // Thin slot-gap separators link adjacent aerodynamic elements.
                if(k<3)for(float u:{.246f,.688f,.883f}){
                    P p=foil(u,.841f);
                    b.prism(p+P{0,.007f+.008f*sin(pi*u),.004f},
                        {.0026f,0,0},{0,.018f+.008f*sin(pi*u),-.005f},{0,0,.021f},gun);
                }
            }
            auto plate=[&](float u,float v){
                return P{s*(.961f+.019f*v),.073f+v*(.184f+.082f*(1-u)),2.199f+.614f*u-.047f*v};
            };
            skin(b,carbon,6,3,-s,plate);
            skin(b,orange,6,1,-s,[&](float u,float v){return plate(u,.83f+.17f*v)+P{s*.0015f,0,0};});
            skin(b,white,2,6,-s,[&](float u,float v){return plate(.182f+.281f*v+.099f*u,.063f+.76f*v)+P{s*.002f,0,0};});
            skin(b,gloss,10,3,-s,[&](float u,float v){
                return plate(u,.074f*v)+P{.024f*s*sin(.5f*pi*(1-v)),0,0};
            });
            skin(b,orange,9,1,-s,[&](float u,float v){
                return plate(.33f+.648f*u,.093f+.041f*u*v)+P{.002f*s,0,0};
            });
            b.block({s*.093f,.142f,2.789f},{.027f,.127f,.143f},carbon);
        }
    }

    void build(Geo wheels[4]){
        rear();
        floor();
        chassis();
        pilot();
        nose();
        for(int i=0;i<4;i++){
            float s=i%2?1.f:-1.f;
            wheel(wheels[i],s,i>=2);
            suspension(s,i>=2);
            if(i<2)pod(s);
        }
    }
};
} // namespace zep_formula

inline void formula(Geo& body,Geo wheels[4]){
    zep_formula::Car{body}.build(wheels);
}

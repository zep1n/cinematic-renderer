#pragma once
#include "geo.hpp"

// Power-plant service quarter. The tall stacks form a broken silhouette;
// the left-hand podiums step down to clear the FPV descent.
inline void city(Geo& s){
    uint32_t seed=742591;
    auto rnd=[&](){seed=1664525u*seed+1013904223u;return (seed>>8)*(1.f/16777216.f);};
    constexpr P Y={0,1,0};
    const Mat pad(0x484f57,.55,.23,0,51), tin(0x828b8b,.23,.69,0,52), coal(0x29343a,.32,.28,0,52),
        glass(0x495e69,.17,.62,0,53), stone(0x6c7177,.53,.16,0,54), vent(0x384148,.41,.59,0,55),
        blue(0x2874ef,.31,0,1.81,56), rose(0xe03a80,.23,0,1.17,56), arc(0xe0f5ff,.34,0,2.49,56),
        amber(0xf29461,.21,0,.63,56), red(0xfb4326,.32,0,4.8,56);
    s.quad({-860,-5,-545},{-860,-5,760},{860,-5,760},{860,-5,-545},pad);
    for(int side:{-1,1}){
        float sg=side;
        // Retaining face, drainage ledge and service decks.
        for(float z=-402;z<402;z+=6){
            auto v=[&](float t,float x,float h){return pathAt(z+t,sg*x,h);};
            s.quad(v(0,7.85,-4.99),v(6,7.85,-4.99),v(6,7.85,-.05),v(0,7.85,-.05),stone);
            s.quad(v(0,7.85,-.05),v(6,7.85,-.05),v(6,12.4,-.05),v(0,12.4,-.05),pad);
            if(z>132)continue;
            for(int k=0;k<3;k++){
                float x=10.85f+.47f*k,h=side<0?5.84f:3.67f;
                h+=.47f*k;
                s.rod(v(0,x,h),v(6,x,h),k==1?.254f:.132f,k==1?tin:coal,7);
                s.rod(v(0,x,h),v(.134,x,h),k==1?.305f:.17f,tin,7);
            }
            s.rod(v(0,11,-3.92),v(0,11,6.57),.18,coal,6);
            s.rod(v(0,10.5,side<0?5.56f:3.43f),v(0,12.27,side<0?5.56f:3.43f),.137,tin,6);
            if(rnd()>.75f)s.rod(v(0,10.62,2.1),v(1.4,10.62,2.1),.071,rnd()>.3?arc:amber,5);
        }
        for(int tier=0;tier<2;tier++){
            float z=-386+rnd()*8;
            while(z<121){
                float w=tier==0?10+14*rnd():17+16*rnd();
                float depth=tier==0?8+7*rnd():12+16*rnd();
                float pos=z+w*.5f;
                float lane=tier==0?13.1f+rnd()*3:33.f+rnd()*6;
                float h=tier==0?6+28*rnd():28+81*rnd();
                if(side<0&&z<-73){
                    float cap=tier==0?11+.68f*std::max(0.f,-z-w-133.f):36+.70f*std::max(0.f,-z-w-133.f);
                    h=std::min(h,cap);
                }
                if(tier==0&&side>0&&z>-176&&z<-96)h*=.77f;
                float a=heading(pos);
                P x=rightX(a)*sg,f=forwardZ(a),pivot=pathAt(pos,sg*lane);
                auto at=[&](float l,float y,float u){return pivot+l*x+y*Y+u*f;};
                auto eq=[&](float l,float y,float u,float L,float H,float W,Mat m){s.prism(at(l,y,u),x*(L*.5f),Y*(H*.5f),f*(W*.5f),m);};
                bool tower=tier!=0||h>24;
                float lip=w*.5f;
                eq(.5*depth,(h-5)*.5,0,depth,h+5,w,tower?glass:stone);
                // Mechanical floors and glazed service strips.
                for(float y=7+3*rnd();y<h-.9;y+=7.2+7.2*rnd()){
                    eq(.5*depth,y,0,depth+.39,.36,w+.52,coal);
                    eq(-.21,y+.21,0,.16,.052,w+.52,tin);
                    if(rnd()>.65)eq(-.27,y-.078,(rnd()-.5)*w*.58,.097,.127,w*(.09+.27*rnd()),rnd()>.27?blue:arc);
                }
                eq(depth*.5,h+.16,0,depth+.74,.53,w+.64,tin);
                eq(depth*.5,h+.47,0,depth-.6,.16,w-.36,pad);
                eq(-.31,h-.72,0,.56,1.19,w+.57,vent);
                eq(.16,(h-2)*.47,-lip,.91,h+1,.71,coal);
                eq(depth*.68,h*.41,-lip,.86,h*1.175,.52,tin);
                if(!tower){
                    for(float d=-lip+1.8;d<lip;d+=3.6){
                        eq(-.16,h*.47,d,.47,h,.21,tin);
                        if(rnd()>.51)eq(-.23,3.3,d-.66,.12,.17,.8,rnd()>.2?arc:amber);
                    }
                    if(rnd()>.58)eq(-.315,h-1.76,0,.14,.18,w*.62,rnd()>.27?blue:rose);
                }else{
                    float slot=rnd()*.36+.23;
                    eq(.5f*depth,h*.53,-lip-.06,depth*.31,h*.85,.22,vent);
                    if(rnd()>.48)eq(.355f*depth,h*.66,-lip-.23,.22,slot*h,.21,rnd()>.27?blue:rose);
                    float x0=1.81f+.13f*depth;
                    auto count=1+int(rnd()*3);
                    for(int j=0;j<count;j++){
                        P base=at(x0+j*1.3f,h+.1f,lip-.72);
                        float rise=2.2f+5.7f*rnd();
                        s.rod(base,base+Y*rise,.33,tin,8,.23);
                        s.rod(base+Y*rise,base+Y*(rise+.31f),.248,j==0&&rnd()>.58f?red:coal,8);
                    }
                }
                float ch=h+.66;
                // Chillers, ducts, access shafts and utility lighting on the wet roof.
                for(int j=0;j<2;j++){
                    float xx=depth*(.27f+.413f*j),yy=1.1f+2.72f*rnd();
                    eq(xx,ch+yy*.5,0,depth*.228,yy,w*.341,j?vent:stone);
                    eq(xx,ch+yy,0,depth*.24,.29,w*.333,pad);
                    for(int k:{-1,1}){
                        P p=at(xx,ch+yy+.14f,k*.084f*w);
                        s.rod(p,p+Y*.193f,.077*std::min(w,depth),coal,9);
                    }
                    eq(xx,ch+.31,-.317*w,.41,.51,w*.292,tin);
                    if(rnd()>.45)eq(xx,ch+.12,.20*w,1.87,.17,.21,rnd()>.36?arc:amber);
                }
                if(rnd()>.47){
                    float atX=depth*.46;
                    eq(atX,ch+.43,0,.28,.47,w*.849,coal);
                    eq(atX,ch+.68,0,.133,.057,w*.649,rnd()>.51?blue:arc);
                }
                if(tier==1&&rnd()>.63){
                    P end=at(depth-.83f,h+.68f,-lip+1.79f);
                    float elev=7+rnd()*13;
                    s.rod(end,end+Y*elev,.17,tin,5,.044);
                    s.rod(end+Y*elev,end+Y*(elev+.51f),.16,red,6);
                }
                z+=w+(tier==0?2.01f:4.13f)+rnd()*(tier==0?4.64f:9.29f);
            }
        }
        // Extensive distant horizon of staggered towers. Keep the central
        // corridor open even where the track doubles back around the bend.
        for(int row=0;row<5;row++)for(float z=-350+rnd()*13;z<250;){
            float w=16+27*rnd(),x=(86+row*46+9*rnd())*sg,h=22+107*rnd();
            float yaw=.07*(rnd()-.5);
            s.block({x,(h-5)*.5f,z},{32,h+5,w},glass,yaw);
            s.block({x,h,z},{32.65f,1.2f,w+.85f},tin,yaw);
            s.block({x,h+2,z},{18,5,w*.5f},vent,yaw);
            if(rnd()>.56)s.block({x-15.9f*sg,h*.72f,z},{.52f,h*.29f,.55f},rnd()>.35?blue:rose,yaw);
            z+=w+6+rnd()*18;
        }
    }
}

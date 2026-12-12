#pragma once
#include "geo.hpp"

// Separate carriageways for the wet asphalt and the static street furniture.
// Path coordinates are always longitudinal distance, transverse offset, height.
inline void wetset(Geo &s,Geo &paving){
   uint32_t state=14215;
   auto rnd=[&](){state=state*1664525u+1013904223u;return (state>>8)*(1.f/16777216.f);};
   constexpr P Y={0,1,0};
   Mat raw(0x818485,.71,.01,0,31),chassis(0x384145,.35,.45,0,32),nickel(0xb1b6b5,.28,.82,0,32);
   Mat mesh(0x8d9495,.41,.62,0,33),brick(0x53595b,.77,.01,0,34),wall(0x343f44,.37,.15,0,35);
   Mat black(0x151d23,.45,.36,0,32),led(0x2378ff,.3,.12,2.6,36),ice(0xbeedff,.3,.16,1.4,36);
   Mat orchid(0xe76aa9,.38,.02,.37,36);
   for(float z=126;z<414;z+=2){
      paving.quad(pathAt(z,-8.65),pathAt(z+2,-8.65),pathAt(z+2,8.65),pathAt(z,8.65),raw);
   }
   for(int side:{-1,1}){
      bool left=side<0;
      float H=left?2.76f:1.12f;
      // Cast kerb, offset panels, drainage slots, cap and anti-climb fence.
      for(int j=0;j<58;j++){
         float z=132+j*4;
         auto pos=[&](float u,float x,float h){return pathAt(z+u,side*x,h);};
         auto panel=[&](float a,float b,float x,float y,float X,float h,Mat m,U reps=U{1,1}){
            s.quad(pos(a,x,y),pos(b,x,y),pos(b,X,h),pos(a,X,h),m,reps);
         };
         auto wire=[&](float x,float y,float radius,Mat m){s.rod(pos(0,x,y),pos(4,x,y),radius,m,6);};
         panel(0,4,7.055,-.10,7.055,.185,black);
         panel(0,4,7.055,.185,7.24,.41,raw);
         panel(0,4,7.24,.41,7.24,H,raw);
         if(left){
            panel(0,4,7.208,1.1,7.208,H-.11,wall,U{8,4});
            wire(7.18,1.08,.027,chassis);
         }
         panel(0,4,7.215,H,7.68,H,chassis);
         panel(0,4,7.19,H-.17,7.19,H,black);
         panel(0,4,7.165,H-.158,7.165,H-.139,nickel);
         panel(0,4,7.16,H-.025,7.18,H+.009,nickel);
         panel(0,.039,7.174,.41,7.174,H,black);
         panel(.13,1.07,7.039,.08,7.039,.15,chassis);
         if(rnd()>.28 || (z>204&&z<226)){
            float a=.24+1.61*rnd(),b=a+(left?1.21f:.78f);
            panel(a-.11,b+.12,7.15,H-.135,7.15,H-.017,chassis);
            panel(a,b,7.139,H-.11,7.139,H-.041,led);
         }
         // Wire cloth, its fastening channels and lacing cables follow the curve.
         float cap=H+(left?2.37f:2.04f);
         panel(0,4,7.48,H,7.48,cap,mesh,U{23,14});
         panel(0,4,7.48,cap,7.13,cap+.36,mesh,U{23,3});
         wire(7.13,cap+.36,.027,nickel);
         wire(7.465,cap,.025,nickel);
         wire(7.465,cap-.22,.018,chassis);
         wire(7.465,H+.21,.012,chassis);
         wire(7.455,H+.76,.008,nickel);
         wire(7.455,H+1.32,.008,nickel);
         s.rod(pos(0,7.42,H-.06),pos(0,7.42,cap),.071,chassis,8);
         s.rod(pos(0,7.42,cap),pos(0,7.08,cap+.38),.061,chassis,8);
         for(float h:{H+.135f,cap-.12f})s.rod(pos(0,7.42,h),pos(0,7.42,h+.083),.083,nickel,8);
         if(j%3==1)s.rod(pos(0,7.53,H),pos(4,7.53,cap),.031,chassis,6);
         if(j%4==2)s.rod(pos(4,7.565,H),pos(0,7.565,cap),.025,nickel,6);
         if(j%5==4){
            s.block(pos(.24,7.57,H+.33),{.22f,.49f,.33f},black,heading(z));
            s.block(pos(.24,7.475,H+.44),{.072f,.057f,.17f},ice,heading(z));
         }
      }
      // Each fixture has five separate recessed lamps with a narrow wet lip.
      for(float z=left?152:164;z<360;z+=left?24:48){
         float high=left?11.f:10.5f;
         P center=pathAt(z,side*7.75f,high),pole=pathAt(z,side*8.37f);
         P X=rightX(heading(z)),Z=forwardZ(heading(z));
         P F=norm(-Z-X*(side*.52f)-Y*.66f),R=norm(cp(F,Y)),U=norm(cp(R,F));
         s.rod(pole,pole+Y*(high-.42f),.126,chassis,10,.071);
         s.rod(pole+Y*(high-1.36f),center-Y*.32f,.054,nickel,8);
         s.rod(pole+Y*(high-.66f),center-Y*.66f,.062,chassis,8);
         s.rod(center-Y*.70f,center,.047,nickel,8);
         s.rod(center-Y*.49f-R*.63f,center-Y*.49f+R*.63f,.036,nickel,8);
         s.prism(center-F*.165f,R*1.063f,U*.105f,F*.067f,chassis);
         for(int l=-2;l<=2;l++){
            P c=center+R*(l*.47f);
            s.rod(c-F*.177f,c,.138,chassis,10,.20);
            s.rod(c-F*.01f,c+F*.035f,.193,nickel,12);
            s.rod(c+F*.036f,c+F*.04f,.144,Mat(0xe0f3ff,.2,.1,left?32.f:8.f,37),16);
            if(l%2==0)s.rod(c-Y*.52f,c,.019,nickel,6);
         }
      }
      // A low service gallery and more distant, irregular industrial blocks.
      for(float z=124;z<345;){
         float w=10+13*rnd(), h=(left?4.7:7.4)+rnd()*6.f, a=heading(z);
         float near=(left?14.f:12.3f)+rnd()*3.9f;
         P x=rightX(a)*float(side),f=forwardZ(a),c=pathAt(z,side*near);
         s.prism(c+4.f*x+Y*(h*.5f),x*4.f,Y*(h*.5f),f*(w*.5f),brick);
         s.prism(c+Y*h,x*.47f,Y*.15f,f*(w*.5f+.32f),chassis);
         float lintel=4.7f+2*rnd();
         for(float k=-w*.5f;k<w*.48f;k+=2.9f){
            P q=c+f*k;
            s.prism(q+Y*(h*.5f),x*.174f,Y*(h*.5f),f*.082f,chassis);
            if(k<-w*.44f||rnd()<.16f){
               s.rod(q-.21f*x,q-.21f*x+Y*h,.089,chassis,8);
               s.rod(q-.21f*x+f*.31f,q-.21f*x+f*.31f+Y*h,.048,nickel,6);
            }
            if(k+2.6f<w*.5f&&lintel<h&&rnd()>.45f){
               s.prism(q+Y*lintel+f*1.31f-x*.063f,x*.061f,Y*.12f,f*1.17f,black);
               s.prism(q+Y*lintel+f*1.31f-x*.136f,x*.011f,Y*.052f,f*(.21f+.56f*rnd()),rnd()<.19f?orchid:Mat(0xebebe0,.4,0,.22,36));
            }
         }
         if(!left&&z>190&&z<290&&rnd()<.65f){
            P q=c+Y*5.29f-x*.38f;
            for(int j=0;j<3;j++)s.prism(q+f*(j*.62f),x*.057f,Y*.059f,f*.18f,orchid);
            s.prism(q-Y*.53f,x*.057f,Y*.46f,f*.038f,orchid);
         }
         z+=w+2+7*rnd();
      }
      for(float z=126;z<368;){
         float w=12+18*rnd(), depth=12+11*rnd();
         float h=15+20*rnd()+(rnd()>.77f?20.f:0.f);
         float a=heading(z)+(rnd()-.5f)*.28f;
         P x=rightX(a),f=forwardZ(a),base=pathAt(z,side*(38.f+14*rnd()));
         Mat facade(0x233038,.4,.12,0,38);
         s.prism(base+Y*(h*.5f),x*(depth*.5f),Y*(h*.5f),f*(w*.5f),facade);
         for(float b=5.6f;b<h;b+=7.8f)s.prism(base+Y*b,x*(depth*.5f+.14f),Y*.145f,f*(w*.5f+.17f),chassis);
         for(int i=0;i<3;i++)s.prism(base+Y*h+x*((rnd()-.5f)*depth*.65f)+f*((rnd()-.5f)*w*.5f),x*2.f,Y*(.84f+3*rnd()),f*2.f,wall);
         z+=w+5*rnd();
      }
   }
}


inline void lowerBlocks(Geo &s,Geo &paving){
   uint32_t state=14215;
   auto rnd=[&](){state=state*1664525u+1013904223u;return (state>>8)*(1.f/16777216.f);};
   constexpr P Y={0,1,0};
   Mat raw(0x818485,.71,.01,0,31),chassis(0x384145,.35,.45,0,32),nickel(0xb1b6b5,.28,.82,0,32);
   Mat mesh(0x8d9495,.41,.62,0,33),brick(0x53595b,.77,.01,0,34),wall(0x343f44,.37,.15,0,35);
   Mat black(0x151d23,.45,.36,0,32),led(0x2378ff,.3,.12,2.6,36),ice(0xbeedff,.3,.16,1.4,36);
   Mat orchid(0xe76aa9,.38,.02,.37,36);
   for(float z=-398;z<126;z+=2){
      paving.quad(pathAt(z,-8.65),pathAt(z+2,-8.65),pathAt(z+2,8.65),pathAt(z,8.65),raw);
   }
   for(int side:{-1,1}){
      bool left=side<0;
      float H=left?2.76f:1.12f;
      // Cast kerb, offset panels, drainage slots, cap and anti-climb fence.
      for(int j=0;j<132;j++){
         float z=-396+j*4;
         auto pos=[&](float u,float x,float h){return pathAt(z+u,side*x,h);};
         auto panel=[&](float a,float b,float x,float y,float X,float h,Mat m,U reps=U{1,1}){
            s.quad(pos(a,x,y),pos(b,x,y),pos(b,X,h),pos(a,X,h),m,reps);
         };
         auto wire=[&](float x,float y,float radius,Mat m){s.rod(pos(0,x,y),pos(4,x,y),radius,m,6);};
         panel(0,4,7.055,-.10,7.055,.185,black);
         panel(0,4,7.055,.185,7.24,.41,raw);
         panel(0,4,7.24,.41,7.24,H,raw);
         if(left){
            panel(0,4,7.208,1.1,7.208,H-.11,wall,U{8,4});
            wire(7.18,1.08,.027,chassis);
         }
         panel(0,4,7.215,H,7.68,H,chassis);
         panel(0,4,7.19,H-.17,7.19,H,black);
         panel(0,4,7.165,H-.158,7.165,H-.139,nickel);
         panel(0,4,7.16,H-.025,7.18,H+.009,nickel);
         panel(0,.039,7.174,.41,7.174,H,black);
         panel(.13,1.07,7.039,.08,7.039,.15,chassis);
         if(rnd()>.28 || (z>204&&z<226)){
            float a=.24+1.61*rnd(),b=a+(left?1.21f:.78f);
            panel(a-.11,b+.12,7.15,H-.135,7.15,H-.017,chassis);
            panel(a,b,7.139,H-.11,7.139,H-.041,led);
         }
         // Wire cloth, its fastening channels and lacing cables follow the curve.
         float cap=H+(left?2.37f:2.04f);
         panel(0,4,7.48,H,7.48,cap,mesh,U{23,14});
         panel(0,4,7.48,cap,7.13,cap+.36,mesh,U{23,3});
         wire(7.13,cap+.36,.027,nickel);
         wire(7.465,cap,.025,nickel);
         wire(7.465,cap-.22,.018,chassis);
         wire(7.465,H+.21,.012,chassis);
         wire(7.455,H+.76,.008,nickel);
         wire(7.455,H+1.32,.008,nickel);
         s.rod(pos(0,7.42,H-.06),pos(0,7.42,cap),.071,chassis,8);
         s.rod(pos(0,7.42,cap),pos(0,7.08,cap+.38),.061,chassis,8);
         for(float h:{H+.135f,cap-.12f})s.rod(pos(0,7.42,h),pos(0,7.42,h+.083),.083,nickel,8);
         if(j%3==1)s.rod(pos(0,7.53,H),pos(4,7.53,cap),.031,chassis,6);
         if(j%4==2)s.rod(pos(4,7.565,H),pos(0,7.565,cap),.025,nickel,6);
         if(j%5==4){
            s.block(pos(.24,7.57,H+.33),{.22f,.49f,.33f},black,heading(z));
            s.block(pos(.24,7.475,H+.44),{.072f,.057f,.17f},ice,heading(z));
         }
      }
      // Each fixture has five separate recessed lamps with a narrow wet lip.
      for(float z=left?-376:-364;z<(left?152:164);z+=left?24:48){
         float high=left?11.f:10.5f;
         P center=pathAt(z,side*7.75f,high),pole=pathAt(z,side*8.37f);
         P X=rightX(heading(z)),Z=forwardZ(heading(z));
         P F=norm(-Z-X*(side*.52f)-Y*.66f),R=norm(cp(F,Y)),U=norm(cp(R,F));
         s.rod(pole,pole+Y*(high-.42f),.126,chassis,10,.071);
         s.rod(pole+Y*(high-1.36f),center-Y*.32f,.054,nickel,8);
         s.rod(pole+Y*(high-.66f),center-Y*.66f,.062,chassis,8);
         s.rod(center-Y*.70f,center,.047,nickel,8);
         s.rod(center-Y*.49f-R*.63f,center-Y*.49f+R*.63f,.036,nickel,8);
         s.prism(center-F*.165f,R*1.063f,U*.105f,F*.067f,chassis);
         for(int l=-2;l<=2;l++){
            P c=center+R*(l*.47f);
            s.rod(c-F*.177f,c,.138,chassis,10,.20);
            s.rod(c-F*.01f,c+F*.035f,.193,nickel,12);
            s.rod(c+F*.036f,c+F*.04f,.144,Mat(0xe0f3ff,.2,.1,left?32.f:8.f,37),16);
            if(l%2==0)s.rod(c-Y*.52f,c,.019,nickel,6);
         }
      }
   }
}
